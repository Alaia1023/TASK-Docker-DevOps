<?php

namespace App\Http\Controllers;

use App\Services\Domain;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

/** Marketplace offers and confirmed, private client/worker matches. */
class ServiceController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $viewer = (int) $request->user()->id;
        $query = DB::table('services')->whereNull('services.removed_at')
            ->whereIn('worker_id', DB::table('users')->whereNull('suspended_at')->select('id'));
        $blocked = Domain::blockedIds($viewer);
        if ($blocked) {
            $query->whereNotIn('worker_id', $blocked);
        }
        if ($request->boolean('mine')) {
            $query->where('worker_id', $viewer);
        }
        if ($request->boolean('favorites')) {
            $query->whereIn('id', DB::table('favorites')->where('user_id', $viewer)->where('type', 'service')->select('target_id'));
        }
        if ($search = trim((string) $request->query('search', ''))) {
            $query->where(function ($q) use ($search) {
                $q->where('title', 'like', '%'.$search.'%')->orWhere('description', 'like', '%'.$search.'%');
            });
        }
        foreach (['category', 'location'] as $filter) {
            if ($value = trim((string) $request->query($filter, ''))) {
                $query->where($filter, 'like', '%'.$value.'%');
            }
        }

        return response()->json(['data' => $query->orderByDesc('id')->limit(100)->get()
            ->map(fn ($service) => Domain::service($service, $viewer))->all()]);
    }

    public function store(Request $request): JsonResponse
    {
        Domain::requireWorker($request->user());
        $values = $request->validate($this->rules());
        $id = DB::table('services')->insertGetId($values + [
            'worker_id' => $request->user()->id,
            'views' => 0, 'created_at' => now(), 'updated_at' => now(),
        ]);

        return response()->json(['data' => Domain::service($id, (int) $request->user()->id)], 201);
    }

    public function show(Request $request, int $id): JsonResponse
    {
        $service = $this->visibleService($id, (int) $request->user()->id);
        if ((int) $service->worker_id !== (int) $request->user()->id) {
            DB::table('services')->where('id', $id)->increment('views');
            $service = Domain::find('services', $id);
        }

        return response()->json(['data' => Domain::service($service, (int) $request->user()->id)]);
    }

    public function update(Request $request, int $id): JsonResponse
    {
        $service = Domain::find('services', $id);
        abort_unless((int) $service->worker_id === (int) $request->user()->id, 403, 'Ce service ne vous appartient pas.');
        abort_if($service->removed_at !== null, 409, 'Ce service a été retiré.');
        $values = $request->validate($this->rules(true));
        DB::table('services')->where('id', $id)->update($values + ['updated_at' => now()]);

        return response()->json(['data' => Domain::service($id, (int) $request->user()->id)]);
    }

    public function destroy(Request $request, int $id): JsonResponse
    {
        $service = Domain::find('services', $id);
        abort_unless((int) $service->worker_id === (int) $request->user()->id, 403, 'Ce service ne vous appartient pas.');
        DB::transaction(function () use ($id) {
            DB::table('services')->where('id', $id)->update(['removed_at' => now(), 'updated_at' => now()]);
            DB::table('interests')->where('service_id', $id)->where('status', 'pending')->update(['status' => 'rejected', 'updated_at' => now()]);
        });

        return response()->json(['data' => ['message' => 'Service retiré.']]);
    }

    public function interest(Request $request, int $id): JsonResponse
    {
        $viewer = (int) $request->user()->id;
        $values = $request->validate(['message' => ['nullable', 'string', 'max:2000']]);
        $service = $this->visibleService($id, $viewer);
        abort_if((int) $service->worker_id === $viewer, 403, 'Vous ne pouvez pas demander votre propre service.');
        $interestId = DB::transaction(function () use ($id, $viewer, $values, $service) {
            $existing = DB::table('interests')->where('service_id', $id)->where('client_id', $viewer)->first();
            abort_if($existing !== null, 409, 'Une demande a déjà été envoyée pour ce service.');
            $newId = DB::table('interests')->insertGetId([
                'service_id' => $id, 'client_id' => $viewer, 'message' => $values['message'] ?? '',
                'status' => 'pending', 'created_at' => now(), 'updated_at' => now(),
            ]);
            Domain::notify((int) $service->worker_id, 'service_interest', 'Nouvelle demande',
                'Un client souhaite échanger au sujet de votre service.', 'interest', $newId);

            return $newId;
        });

        return response()->json(['data' => Domain::interest($interestId)], 201);
    }

    public function interests(Request $request): JsonResponse
    {
        $viewer = (int) $request->user()->id;
        $ids = DB::table('services')->where('worker_id', $viewer)->select('id');
        $query = DB::table('interests')->where(fn ($q) => $q->where('client_id', $viewer)->orWhereIn('service_id', $ids));
        $items = $query->orderByDesc('id')->limit(100)->get()->map(fn ($interest) => Domain::interest($interest))->all();

        return response()->json(['data' => $items]);
    }

    public function respondInterest(Request $request, int $id): JsonResponse
    {
        $values = $request->validate(['accept' => ['required', 'boolean']]);
        $viewer = (int) $request->user()->id;
        $result = DB::transaction(function () use ($id, $values, $viewer) {
            $interest = Domain::find('interests', $id);
            $service = Domain::find('services', (int) $interest->service_id);
            abort_unless((int) $service->worker_id === $viewer, 403, 'Seul le propriétaire peut répondre.');
            abort_unless($interest->status === 'pending', 409, 'Cette demande a déjà reçu une réponse.');
            abort_if($service->removed_at !== null, 409, 'Ce service a été retiré.');
            abort_if(Domain::blocked($viewer, (int) $interest->client_id), 403, 'Cette interaction est bloquée.');
            $client = Domain::find('users', (int) $interest->client_id);
            abort_if($client->suspended_at !== null, 409, 'Ce compte est suspendu.');
            $conversationId = null;
            if ($values['accept']) {
                $conversationId = DB::table('conversations')->insertGetId([
                    'task_id' => null, 'service_id' => $service->id,
                    'client_id' => $interest->client_id, 'worker_id' => $viewer,
                    'created_at' => now(), 'updated_at' => now(),
                ]);
            }
            $changed = DB::table('interests')->where('id', $id)->where('status', 'pending')->update([
                'status' => $values['accept'] ? 'accepted' : 'rejected',
                'conversation_id' => $conversationId, 'updated_at' => now(),
            ]);
            abort_unless($changed === 1, 409, 'La demande a changé, actualisez la page.');
            Domain::notify((int) $interest->client_id, $values['accept'] ? 'interest_accepted' : 'interest_rejected',
                $values['accept'] ? 'Demande acceptée' : 'Demande refusée',
                $values['accept'] ? 'Le travailleur a accepté : la conversation est ouverte.' : 'Le travailleur a refusé votre demande.',
                $values['accept'] ? 'conversation' : 'service', $conversationId ?? (int) $service->id);

            return ['interest' => Domain::interest($id), 'conversation_id' => $conversationId];
        });

        return response()->json(['data' => $result]);
    }

    private function visibleService(int $id, int $viewer): object
    {
        $service = Domain::find('services', $id);
        abort_if($service->removed_at !== null, 404, 'Service introuvable.');
        $worker = Domain::find('users', (int) $service->worker_id);
        abort_if($worker->suspended_at !== null, 404, 'Service indisponible.');
        abort_if(Domain::blocked($viewer, (int) $service->worker_id), 403, 'Cette interaction est bloquée.');

        return $service;
    }

    private function rules(bool $partial = false): array
    {
        $required = $partial ? 'sometimes' : 'required';

        return [
            'title' => [$required, 'string', 'min:3', 'max:160'],
            'description' => [$required, 'string', 'min:10', 'max:10000'],
            'category' => [$required, 'string', 'max:80'],
            'price' => [$required, 'numeric', 'min:0', 'max:1000000'],
            'location' => [$required, 'string', 'max:160'],
        ];
    }
}
