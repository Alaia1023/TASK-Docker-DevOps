<?php

namespace App\Http\Controllers;

use App\Models\User;
use App\Services\Domain;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\Rule;

/** Reports, blocks and audited administrator actions. */
class ModerationController extends Controller
{
    public function report(Request $request): JsonResponse
    {
        $values = $request->validate([
            'target_type' => ['required', Rule::in(['user', 'task', 'message', 'review', 'service'])],
            'target_id' => ['required', 'integer', 'min:1'],
            'reason' => ['required', 'string', 'min:3', 'max:250'],
            'details' => ['nullable', 'string', 'max:5000'],
        ]);
        $reporter = (int) $request->user()->id;
        $targetUser = $this->targetUser($values['target_type'], (int) $values['target_id'], $reporter);
        abort_if($targetUser === $reporter, 403, 'Vous ne pouvez pas signaler votre propre contenu.');
        $existing = DB::table('reports')->where('reporter_id', $reporter)->where('target_type', $values['target_type'])
            ->where('target_id', $values['target_id'])->where('status', 'pending')->first();
        if ($existing) {
            return response()->json(['data' => $this->reportResource($existing)]);
        }
        $id = DB::table('reports')->insertGetId($values + [
            'reporter_id' => $reporter, 'target_user_id' => $targetUser,
            'status' => 'pending', 'created_at' => now(), 'updated_at' => now(),
        ]);
        foreach (DB::table('users')->where('is_admin', true)->whereNull('suspended_at')->pluck('id') as $admin) {
            Domain::notify((int) $admin, 'report_created', 'Nouveau signalement', 'Un contenu attend une vérification.', 'report', $id);
        }

        return response()->json(['data' => $this->reportResource(Domain::find('reports', $id))], 201);
    }

    public function block(Request $request): JsonResponse
    {
        $values = $request->validate(['user_id' => ['required', 'integer', 'exists:users,id']]);
        $viewer = (int) $request->user()->id;
        $target = (int) $values['user_id'];
        abort_if($viewer === $target, 422, 'Vous ne pouvez pas vous bloquer vous-même.');
        $result = DB::transaction(function () use ($viewer, $target) {
            $existing = DB::table('blocks')->where('user_id', $viewer)->where('blocked_user_id', $target)->first();
            if ($existing) {
                DB::table('blocks')->where('id', $existing->id)->delete();

                return false;
            }
            DB::table('blocks')->insert([
                'user_id' => $viewer, 'blocked_user_id' => $target,
                'created_at' => now(), 'updated_at' => now(),
            ]);

            return true;
        });

        return response()->json(['data' => ['blocked' => $result]]);
    }

    public function overview(Request $request): JsonResponse
    {
        Domain::requireAdmin($request->user());

        return response()->json(['data' => [
            'users' => DB::table('users')->count(),
            'tasks' => DB::table('tasks')->whereNull('removed_at')->count(),
            'reports' => DB::table('reports')->where('status', 'pending')->count(),
            'disputes' => DB::table('disputes')->where('status', 'open')->count(),
        ]]);
    }

    public function reports(Request $request): JsonResponse
    {
        Domain::requireAdmin($request->user());

        return response()->json(['data' => DB::table('reports')->orderByDesc('id')->limit(100)->get()
            ->map(fn ($report) => $this->reportResource($report))->all()]);
    }

    public function updateReport(Request $request, int $id): JsonResponse
    {
        Domain::requireAdmin($request->user());
        $values = $request->validate([
            'status' => ['required', Rule::in(['reviewed', 'dismissed'])],
            'action' => ['required', Rule::in(['none', 'warn', 'suspend', 'remove_content'])],
            'notes' => ['nullable', 'string', 'max:5000'],
        ]);
        abort_if($values['status'] === 'dismissed' && $values['action'] !== 'none', 422, 'Un signalement classé ne doit pas déclencher de sanction.');
        $admin = (int) $request->user()->id;
        $report = DB::transaction(function () use ($id, $values, $admin) {
            $report = Domain::find('reports', $id);
            abort_unless($report->status === 'pending', 409, 'Ce signalement a déjà été traité.');
            if ($values['action'] === 'suspend') {
                abort_if((int) $report->target_user_id === $admin, 403, 'Vous ne pouvez pas suspendre votre compte.');
                $this->suspend((int) $report->target_user_id, true);
            } elseif ($values['action'] === 'remove_content') {
                abort_if($report->target_type === 'user', 422, 'Utilisez une suspension pour un compte utilisateur.');
                $this->removeContent($report->target_type, (int) $report->target_id);
            }
            DB::table('reports')->where('id', $id)->update($values + ['reviewed_by' => $admin, 'updated_at' => now()]);
            $this->audit($admin, 'report_'.$values['action'], 'report', $id, $values['notes'] ?? '');
            if ($values['action'] === 'warn') {
                Domain::notify((int) $report->target_user_id, 'moderation_warning', 'Avertissement de modération',
                    $values['notes'] ?? 'Un signalement a été confirmé. Merci de respecter les règles.', 'report', $id);
            }
            Domain::notify((int) $report->reporter_id, 'report_reviewed', 'Signalement traité',
                'La modération a examiné votre signalement.', 'report', $id);

            return Domain::find('reports', $id);
        });

        return response()->json(['data' => $this->reportResource($report)]);
    }

    public function disputes(Request $request): JsonResponse
    {
        Domain::requireAdmin($request->user());

        return response()->json(['data' => DB::table('disputes')->orderByDesc('id')->limit(100)->get()
            ->map(fn ($dispute) => $this->disputeResource($dispute))->all()]);
    }

    public function resolveDispute(Request $request, int $id): JsonResponse
    {
        Domain::requireAdmin($request->user());
        $values = $request->validate([
            'resolution' => ['required', Rule::in(['cancel', 'resume'])],
            'notes' => ['required', 'string', 'min:3', 'max:5000'],
        ]);
        $admin = (int) $request->user()->id;
        $dispute = DB::transaction(function () use ($id, $values, $admin) {
            $dispute = Domain::find('disputes', $id);
            abort_unless($dispute->status === 'open', 409, 'Ce litige est déjà résolu.');
            $task = Domain::find('tasks', (int) $dispute->task_id);
            abort_unless($task->status === 'disputed', 409, 'La tâche ne se trouve plus en litige.');
            DB::table('disputes')->where('id', $id)->where('status', 'open')->update($values + [
                'status' => 'resolved', 'resolved_by' => $admin, 'updated_at' => now(),
            ]);
            DB::table('tasks')->where('id', $task->id)->update([
                'status' => $values['resolution'] === 'cancel' ? 'cancelled' : 'in_progress', 'updated_at' => now(),
            ]);
            $this->audit($admin, 'dispute_'.$values['resolution'], 'dispute', $id, $values['notes']);
            foreach (array_filter([$task->client_id, $task->worker_id]) as $person) {
                Domain::notify((int) $person, 'dispute_resolved', 'Litige résolu', $values['notes'], 'task', (int) $task->id);
            }

            return Domain::find('disputes', $id);
        });

        return response()->json(['data' => $this->disputeResource($dispute)]);
    }

    public function users(Request $request): JsonResponse
    {
        Domain::requireAdmin($request->user());

        return response()->json(['data' => DB::table('users')->orderByDesc('id')->limit(100)->get()->map(function ($user) {
            return Domain::user((int) $user->id, true) + ['suspended_at' => $user->suspended_at];
        })->all()]);
    }

    public function updateUser(Request $request, int $id): JsonResponse
    {
        Domain::requireAdmin($request->user());
        $values = $request->validate(['suspended' => ['required', 'boolean']]);
        Domain::find('users', $id);
        abort_if($id === (int) $request->user()->id, 403, 'Vous ne pouvez pas modifier votre suspension.');
        DB::transaction(function () use ($request, $id, $values) {
            $this->suspend($id, (bool) $values['suspended']);
            $this->audit((int) $request->user()->id, $values['suspended'] ? 'user_suspend' : 'user_restore', 'user', $id, 'Action explicite administrateur');
        });
        $user = Domain::find('users', $id);

        return response()->json(['data' => Domain::user($id, true) + ['suspended_at' => $user->suspended_at]]);
    }

    private function targetUser(string $type, int $id, int $viewer): int
    {
        $table = ['user' => 'users', 'task' => 'tasks', 'message' => 'messages', 'review' => 'reviews', 'service' => 'services'][$type];
        $target = Domain::find($table, $id);
        if ($type === 'user') {
            return (int) $target->id;
        }
        if (property_exists($target, 'removed_at')) {
            abort_if($target->removed_at !== null, 404, 'Contenu introuvable.');
        }
        if ($type === 'task') {
            abort_if($target->status === 'draft' && (int) $target->client_id !== $viewer, 404, 'Tâche introuvable.');

            return (int) $target->client_id;
        }
        if ($type === 'service') {
            return (int) $target->worker_id;
        }
        if ($type === 'review') {
            return (int) $target->author_id;
        }
        $conversation = Domain::find('conversations', (int) $target->conversation_id);
        abort_unless(in_array($viewer, [(int) $conversation->client_id, (int) $conversation->worker_id], true), 403, 'Conversation privée.');

        return (int) $target->sender_id;
    }

    private function reportResource(object $report): array
    {
        return (array) $report + [
            'reporter' => Domain::user((int) $report->reporter_id),
            'target_user' => Domain::user((int) $report->target_user_id),
        ];
    }

    private function disputeResource(object $dispute): array
    {
        $task = Domain::find('tasks', (int) $dispute->task_id);

        return (array) $dispute + [
            'task' => (array) $task,
            'client' => Domain::user((int) $task->client_id),
            'worker' => $task->worker_id ? Domain::user((int) $task->worker_id) : null,
            'opened_by_user' => Domain::user((int) $dispute->opened_by),
        ];
    }

    private function suspend(int $id, bool $suspended): void
    {
        DB::table('users')->where('id', $id)->update(['suspended_at' => $suspended ? now() : null, 'updated_at' => now()]);
        if ($suspended) {
            User::findOrFail($id)->tokens()->delete();
        }
    }

    private function removeContent(string $type, int $id): void
    {
        if ($type === 'message') {
            DB::table('messages')->where('id', $id)->update(['body' => '[Message retiré par la modération]', 'removed_at' => now(), 'updated_at' => now()]);

            return;
        }
        $table = ['task' => 'tasks', 'service' => 'services', 'review' => 'reviews'][$type];
        DB::table($table)->where('id', $id)->update(['removed_at' => now(), 'updated_at' => now()]);
    }

    private function audit(int $admin, string $action, string $type, int $id, string $details): void
    {
        DB::table('audit_logs')->insert([
            'admin_id' => $admin, 'action' => $action, 'target_type' => $type, 'target_id' => $id,
            'details' => $details, 'created_at' => now(), 'updated_at' => now(),
        ]);
    }
}
