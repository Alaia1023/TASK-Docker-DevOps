<?php

namespace Tests\Feature;

use Illuminate\Support\Facades\DB;

class ValidationAndBoundaryTest extends TaskApiTestCase
{
    public function test_task_creation_rejects_invalid_values_and_cannot_assign_other_users(): void
    {
        $client = $this->account();
        $worker = $this->account(true);
        $this->api($client, 'POST', '/tasks', [
            'title' => 'Valeurs invalides', 'description' => 'Un exemple de saisie incorrecte.',
            'category' => 'Bricolage', 'budget' => -10, 'location' => 'Paris',
            'deadline' => 'not-a-date', 'status' => 'completed',
        ])->assertUnprocessable()->assertJsonValidationErrors(['budget', 'deadline', 'status']);
        $task = $this->task($client, ['client_id' => $worker['id'], 'worker_id' => $worker['id']]);
        $this->assertSame($client['id'], $task['client_id']);
        $this->assertNull($task['worker_id']);
        $this->assertSame('open', $task['status']);
    }

    public function test_worker_cannot_apply_to_a_draft_or_change_the_selected_worker(): void
    {
        $client = $this->account();
        $worker = $this->account(true);
        $other = $this->account(true);
        $draft = $this->task($client, ['status' => 'draft']);
        $response = $this->api($worker, 'POST', '/tasks/'.$draft['id'].'/offers', ['amount' => 40, 'message' => 'Non publiée.']);
        $this->assertContains($response->status(), [404, 409]);
        [$task] = $this->assigned($client, $worker);
        $this->api($client, 'PATCH', '/tasks/'.$task['id'], ['worker_id' => $other['id']])->assertConflict();
        $this->api($client, 'DELETE', '/tasks/'.$task['id'])->assertConflict();
        $this->api($client, 'GET', '/tasks/'.$task['id'])->assertOk()->assertJsonPath('data.worker_id', $worker['id']);
    }

    public function test_message_polling_returns_only_new_messages_and_rejects_empty_content(): void
    {
        $client = $this->account();
        $worker = $this->account(true);
        [$task, $conversation] = $this->assigned($client, $worker);
        $first = $this->api($client, 'POST', '/conversations/'.$conversation.'/messages', ['body' => 'Premier message.'])
            ->assertCreated()->json('data');
        $second = $this->api($worker, 'POST', '/conversations/'.$conversation.'/messages', ['body' => 'Réponse du travailleur.'])
            ->assertCreated()->json('data');
        $this->api($client, 'GET', '/conversations/'.$conversation.'/messages?after_id='.$first['id'])
            ->assertOk()->assertJsonCount(1, 'data')->assertJsonPath('data.0.id', $second['id']);
        $this->api($client, 'POST', '/conversations/'.$conversation.'/messages', ['body' => '   '])->assertUnprocessable();
    }

    public function test_a_user_cannot_report_a_message_from_another_private_conversation(): void
    {
        $client = $this->account();
        $worker = $this->account(true);
        $stranger = $this->account();
        [$task, $conversation] = $this->assigned($client, $worker);
        $message = $this->api($worker, 'POST', '/conversations/'.$conversation.'/messages', ['body' => 'Conversation privée.'])
            ->assertCreated()->json('data');
        $this->api($stranger, 'POST', '/reports', [
            'target_type' => 'message', 'target_id' => $message['id'], 'reason' => 'Tentative hors conversation',
        ])->assertForbidden();
        $this->api($client, 'POST', '/reports', [
            'target_type' => 'message', 'target_id' => $message['id'], 'reason' => 'Signalement du participant',
        ])->assertCreated();
    }

    public function test_overdue_cancellations_escalate_once_while_recent_requests_remain_pending(): void
    {
        $client = $this->account();
        $worker = $this->account(true);
        [$oldTask] = $this->assigned($client, $worker);
        $old = $this->api($client, 'POST', '/tasks/'.$oldTask['id'].'/cancel', ['reason' => 'Demande restée sans réponse.'])
            ->assertSuccessful()->json('data');
        DB::table('task_cancellations')->where('id', $old['id'])->update(['created_at' => now()->subHours(49)]);
        [$recentTask] = $this->assigned($client, $worker);
        $recent = $this->api($worker, 'POST', '/tasks/'.$recentTask['id'].'/cancel', ['reason' => 'Demande récente.'])
            ->assertSuccessful()->json('data');
        $this->artisan('task:escalate-cancellations')->assertSuccessful();
        $this->api($client, 'GET', '/tasks/'.$oldTask['id'])->assertOk()->assertJsonPath('data.status', 'disputed');
        $this->assertDatabaseHas('task_cancellations', ['id' => $recent['id'], 'status' => 'pending']);
        $this->assertDatabaseCount('disputes', 1);
        $this->artisan('task:escalate-cancellations')->assertSuccessful();
        $this->assertDatabaseCount('disputes', 1);
    }
}
