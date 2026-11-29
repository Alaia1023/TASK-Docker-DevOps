<?php

namespace Tests\Feature;

class TaskLifecycleTest extends TaskApiTestCase
{
    public function test_drafts_are_private_and_only_the_owner_can_edit_or_delete_a_task(): void
    {
        $owner = $this->account();
        $stranger = $this->account(true);
        $task = $this->task($owner, ['status' => 'draft']);
        $this->api($stranger, 'GET', '/tasks/'.$task['id'])->assertNotFound();
        $others = $this->api($stranger, 'GET', '/tasks')->assertOk()->json('data');
        $this->assertNotContains($task['id'], array_column($others, 'id'));
        $this->api($owner, 'GET', '/tasks?mine=1')->assertOk()->assertJsonFragment(['id' => $task['id']]);
        $this->api($owner, 'PATCH', '/tasks/'.$task['id'], ['status' => 'open'])->assertOk();
        $this->api($stranger, 'PATCH', '/tasks/'.$task['id'], ['title' => 'Modification interdite'])->assertForbidden();
        $this->api($stranger, 'DELETE', '/tasks/'.$task['id'])->assertForbidden();
        $this->api($owner, 'DELETE', '/tasks/'.$task['id'])->assertSuccessful();
        $this->api($owner, 'GET', '/tasks/'.$task['id'])->assertNotFound();
    }

    public function test_only_other_workers_can_apply_and_duplicate_active_offers_are_rejected(): void
    {
        $owner = $this->account(true);
        $clientOnly = $this->account();
        $worker = $this->account(true);
        $task = $this->task($owner);
        $payload = ['amount' => 50, 'message' => 'Je suis disponible pour cette tâche.'];
        $this->api($owner, 'POST', '/tasks/'.$task['id'].'/offers', $payload)->assertForbidden();
        $this->api($clientOnly, 'POST', '/tasks/'.$task['id'].'/offers', $payload)->assertForbidden();
        $offer = $this->offer($worker, $task);
        $this->api($worker, 'POST', '/tasks/'.$task['id'].'/offers', $payload)->assertConflict();
        $this->api($owner, 'GET', '/tasks/'.$task['id'])->assertOk()->assertJsonPath('data.status', 'in_discussion');
        $this->api($owner, 'DELETE', '/offers/'.$offer['id'])->assertForbidden();
        $this->api($worker, 'DELETE', '/offers/'.$offer['id'])->assertSuccessful();
    }

    public function test_accepting_one_offer_rejects_others_and_prevents_a_second_selection(): void
    {
        $client = $this->account();
        $first = $this->account(true);
        $second = $this->account(true);
        $task = $this->task($client);
        $offerOne = $this->offer($first, $task, 65);
        $offerTwo = $this->offer($second, $task, 70);
        $this->api($first, 'POST', '/offers/'.$offerOne['id'].'/accept')->assertForbidden();
        $selection = $this->api($client, 'POST', '/offers/'.$offerOne['id'].'/accept')
            ->assertOk()->assertJsonPath('data.task.worker_id', $first['id'])->json('data');
        $this->assertNotEmpty($selection['conversation_id']);
        $this->api($client, 'POST', '/offers/'.$offerTwo['id'].'/accept')->assertConflict();
        $this->api($first, 'DELETE', '/offers/'.$offerOne['id'])->assertConflict();
        $this->api($client, 'GET', '/tasks/'.$task['id'])->assertOk()->assertJsonPath('data.worker_id', $first['id']);
        $this->assertDatabaseHas('offers', ['id' => $offerOne['id'], 'status' => 'accepted']);
        $this->assertDatabaseHas('offers', ['id' => $offerTwo['id'], 'status' => 'rejected']);
    }

    public function test_conversation_is_only_visible_to_the_matching_participants(): void
    {
        $client = $this->account();
        $worker = $this->account(true);
        $outsider = $this->account();
        [$task, $conversation] = $this->assigned($client, $worker);
        $this->api($client, 'POST', '/conversations/'.$conversation.'/messages', ['body' => 'Bonjour, convenons du rendez-vous.'])
            ->assertCreated()->assertJsonPath('data.sender_id', $client['id']);
        $this->api($worker, 'GET', '/conversations/'.$conversation.'/messages')->assertOk()->assertJsonCount(1, 'data');
        $this->api($outsider, 'GET', '/conversations/'.$conversation.'/messages')->assertForbidden();
        $this->api($outsider, 'POST', '/conversations/'.$conversation.'/messages', ['body' => 'Intrusion'])->assertForbidden();
        $this->api($outsider, 'GET', '/conversations')->assertOk()->assertJsonCount(0, 'data');
    }

    public function test_completion_and_mutual_reviews_enforce_roles_states_and_uniqueness(): void
    {
        $client = $this->account();
        $worker = $this->account(true);
        $outsider = $this->account();
        [$task] = $this->assigned($client, $worker);
        $id = $task['id'];
        $this->api($client, 'POST', '/tasks/'.$id.'/reviews', ['rating' => 5])->assertConflict();
        $this->api($client, 'POST', '/tasks/'.$id.'/complete')->assertConflict();
        $this->api($outsider, 'POST', '/tasks/'.$id.'/start')->assertForbidden();
        $this->api($worker, 'POST', '/tasks/'.$id.'/start')->assertOk()->assertJsonPath('data.status', 'in_progress');
        $this->api($worker, 'POST', '/tasks/'.$id.'/complete')->assertForbidden();
        $this->api($client, 'POST', '/tasks/'.$id.'/complete')->assertOk()->assertJsonPath('data.status', 'completed');
        $this->api($outsider, 'POST', '/tasks/'.$id.'/reviews', ['rating' => 5])->assertForbidden();
        $this->api($client, 'POST', '/tasks/'.$id.'/reviews', ['rating' => 6])->assertUnprocessable();
        $this->api($client, 'POST', '/tasks/'.$id.'/reviews', ['rating' => 5, 'comment' => 'Intervention soignée.'])->assertCreated();
        $this->api($client, 'POST', '/tasks/'.$id.'/reviews', ['rating' => 4])->assertConflict();
        $this->api($worker, 'POST', '/tasks/'.$id.'/reviews', ['rating' => 4, 'comment' => 'Mission bien décrite.'])->assertCreated();
        $this->api($client, 'GET', '/tasks/'.$id)->assertOk()->assertJsonPath('data.status', 'reviewed');
        $this->api($worker, 'GET', '/me')->assertOk()->assertJsonPath('data.rating_count', 1);
    }

    public function test_owner_can_cancel_open_task_but_after_assignment_agreement_is_required(): void
    {
        $client = $this->account();
        $worker = $this->account(true);
        $open = $this->task($client);
        $this->api($client, 'POST', '/tasks/'.$open['id'].'/cancel', ['reason' => 'Besoin annulé.'])
            ->assertOk()->assertJsonPath('data.status', 'cancelled');
        [$task] = $this->assigned($client, $worker);
        $cancellation = $this->api($worker, 'POST', '/tasks/'.$task['id'].'/cancel', ['reason' => 'Indisponibilité imprévue.'])
            ->assertSuccessful()->assertJsonPath('data.status', 'pending')->json('data');
        $this->api($worker, 'POST', '/cancellations/'.$cancellation['id'].'/respond', ['accept' => true])->assertForbidden();
        $this->api($client, 'POST', '/cancellations/'.$cancellation['id'].'/respond', ['accept' => true])->assertOk();
        $this->api($client, 'GET', '/tasks/'.$task['id'])->assertOk()->assertJsonPath('data.status', 'cancelled');
        $this->api($client, 'POST', '/cancellations/'.$cancellation['id'].'/respond', ['accept' => true])->assertConflict();
    }

    public function test_refused_cancellation_creates_a_dispute_that_a_moderator_can_resolve(): void
    {
        $client = $this->account();
        $worker = $this->account(true);
        $admin = $this->account(false, true);
        [$task] = $this->assigned($client, $worker);
        $request = $this->api($client, 'POST', '/tasks/'.$task['id'].'/cancel', ['reason' => 'Désaccord sur la mission.'])
            ->assertSuccessful()->json('data');
        $this->api($worker, 'POST', '/cancellations/'.$request['id'].'/respond', ['accept' => false])->assertOk();
        $this->api($client, 'GET', '/tasks/'.$task['id'])->assertOk()->assertJsonPath('data.status', 'disputed');
        $disputes = $this->api($admin, 'GET', '/admin/disputes')->assertOk()->json('data');
        $this->assertCount(1, $disputes);
        $this->api($client, 'PATCH', '/admin/disputes/'.$disputes[0]['id'], ['resolution' => 'cancel', 'notes' => 'Décision fictive.'])->assertForbidden();
        $this->api($admin, 'PATCH', '/admin/disputes/'.$disputes[0]['id'], ['resolution' => 'resume', 'notes' => 'Accord trouvé.'])->assertOk();
        $this->api($client, 'GET', '/tasks/'.$task['id'])->assertOk()->assertJsonPath('data.status', 'in_progress');
    }
}
