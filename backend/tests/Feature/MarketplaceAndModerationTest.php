<?php

namespace Tests\Feature;

use App\Models\User;

class MarketplaceAndModerationTest extends TaskApiTestCase
{
    public function test_only_workers_can_publish_services_and_only_the_owner_can_edit_them(): void
    {
        $client = $this->account();
        $worker = $this->account(true);
        $stranger = $this->account(true);
        $this->api($client, 'POST', '/services', [
            'title' => 'Service non autorisé', 'description' => 'Création interdite au compte client.',
            'category' => 'Bricolage', 'price' => 50, 'location' => 'Paris',
        ])->assertForbidden();
        $service = $this->service($worker);
        $this->api($stranger, 'PATCH', '/services/'.$service['id'], ['price' => 1])->assertForbidden();
        $this->api($stranger, 'DELETE', '/services/'.$service['id'])->assertForbidden();
        $this->api($worker, 'PATCH', '/services/'.$service['id'], ['price' => 70])->assertOk();
        $this->api($client, 'GET', '/services/'.$service['id'])->assertOk();
        $this->api($worker, 'GET', '/services/'.$service['id'])->assertOk()->assertJsonPath('data.views', 1);
    }

    public function test_an_interest_opens_a_conversation_only_after_the_worker_accepts(): void
    {
        $client = $this->account();
        $worker = $this->account(true);
        $stranger = $this->account();
        $service = $this->service($worker);
        $this->api($worker, 'POST', '/services/'.$service['id'].'/interests', ['message' => 'Ma propre annonce.'])->assertForbidden();
        $interest = $this->api($client, 'POST', '/services/'.$service['id'].'/interests', [
            'message' => 'Je souhaite réserver ce service.',
        ])->assertCreated()->json('data');
        $this->api($client, 'GET', '/conversations')->assertOk()->assertJsonCount(0, 'data');
        $this->api($stranger, 'GET', '/interests')->assertOk()->assertJsonCount(0, 'data');
        $this->api($client, 'POST', '/interests/'.$interest['id'].'/respond', ['accept' => true])->assertForbidden();
        $selection = $this->api($worker, 'POST', '/interests/'.$interest['id'].'/respond', ['accept' => true])
            ->assertOk()->json('data');
        $this->assertNotEmpty($selection['conversation_id']);
        $this->api($client, 'POST', '/conversations/'.$selection['conversation_id'].'/messages', ['body' => 'Merci pour votre accord.'])
            ->assertCreated();
        $this->api($worker, 'GET', '/conversations')->assertOk()->assertJsonCount(1, 'data');
        $this->api($worker, 'POST', '/interests/'.$interest['id'].'/respond', ['accept' => true])->assertConflict();
    }

    public function test_refusing_an_interest_does_not_create_a_chat(): void
    {
        $client = $this->account();
        $worker = $this->account(true);
        $service = $this->service($worker);
        $interest = $this->api($client, 'POST', '/services/'.$service['id'].'/interests', ['message' => 'Une demande fictive.'])
            ->assertCreated()->json('data');
        $this->api($worker, 'POST', '/interests/'.$interest['id'].'/respond', ['accept' => false])->assertOk();
        $this->api($client, 'GET', '/conversations')->assertOk()->assertJsonCount(0, 'data');
        $this->api($worker, 'GET', '/conversations')->assertOk()->assertJsonCount(0, 'data');
        $notifications = $this->api($client, 'GET', '/notifications')->assertOk()->json('data');
        $this->assertNotEmpty($notifications);
    }

    public function test_favorites_toggle_and_search_filters_apply_to_real_data(): void
    {
        $client = $this->account();
        $worker = $this->account(true);
        $task = $this->task($client, ['title' => 'Réparer une lampe', 'budget' => 45, 'location' => 'Lyon']);
        $this->task($client, ['title' => 'Installer une étagère', 'budget' => 200, 'location' => 'Paris']);
        $service = $this->service($worker);
        $this->api($worker, 'POST', '/favorites', ['type' => 'task', 'id' => $task['id']])
            ->assertOk()->assertJsonPath('data.is_favorite', true);
        $this->api($worker, 'GET', '/tasks?favorites=1')->assertOk()->assertJsonCount(1, 'data')->assertJsonPath('data.0.id', $task['id']);
        $this->api($worker, 'GET', '/tasks?search=lampe&location=Lyon&max_budget=100')->assertOk()->assertJsonCount(1, 'data');
        $this->api($worker, 'GET', '/tasks?min_budget=100')->assertOk()->assertJsonCount(1, 'data');
        $this->api($client, 'POST', '/favorites', ['type' => 'service', 'id' => $service['id']])
            ->assertOk()->assertJsonPath('data.is_favorite', true);
        $this->api($client, 'GET', '/services?favorites=1')->assertOk()->assertJsonCount(1, 'data');
        $this->api($worker, 'POST', '/favorites', ['type' => 'task', 'id' => $task['id']])
            ->assertOk()->assertJsonPath('data.is_favorite', false);
        $this->api($worker, 'GET', '/tasks?favorites=1')->assertOk()->assertJsonCount(0, 'data');
    }

    public function test_blocking_is_mutual_for_messages_applications_and_marketplace_requests(): void
    {
        $client = $this->account();
        $worker = $this->account(true);
        [$task, $conversation] = $this->assigned($client, $worker);
        $open = $this->task($client);
        $service = $this->service($worker);
        $this->api($client, 'POST', '/blocks', ['user_id' => $worker['id']])->assertOk()->assertJsonPath('data.blocked', true);
        $this->api($client, 'POST', '/conversations/'.$conversation.'/messages', ['body' => 'Message bloqué.'])->assertForbidden();
        $this->api($worker, 'POST', '/conversations/'.$conversation.'/messages', ['body' => 'Autre direction bloquée.'])->assertForbidden();
        $this->api($worker, 'POST', '/tasks/'.$open['id'].'/offers', ['amount' => 50, 'message' => 'Offre après blocage.'])->assertForbidden();
        $this->api($client, 'POST', '/services/'.$service['id'].'/interests', ['message' => 'Intérêt après blocage.'])->assertForbidden();
        $tasks = $this->api($worker, 'GET', '/tasks')->assertOk()->json('data');
        $this->assertNotContains($open['id'], array_column($tasks, 'id'));
        $services = $this->api($client, 'GET', '/services')->assertOk()->json('data');
        $this->assertNotContains($service['id'], array_column($services, 'id'));
        // Previously matched conversations remain visible to retain context/reporting.
        $this->api($worker, 'GET', '/conversations')->assertOk()->assertJsonCount(1, 'data');
        $this->api($client, 'POST', '/blocks', ['user_id' => $worker['id']])->assertOk()->assertJsonPath('data.blocked', false);
        $this->api($worker, 'POST', '/conversations/'.$conversation.'/messages', ['body' => 'Contact rétabli.'])->assertCreated();
    }

    public function test_notification_read_state_is_private_to_its_owner(): void
    {
        $client = $this->account();
        $worker = $this->account(true);
        $stranger = $this->account();
        $task = $this->task($client);
        $this->offer($worker, $task);
        $notifications = $this->api($client, 'GET', '/notifications?unread=1')->assertOk()->json('data');
        $this->assertNotEmpty($notifications);
        $id = $notifications[0]['id'];
        $this->api($stranger, 'POST', '/notifications/'.$id.'/read')->assertForbidden();
        $this->api($client, 'POST', '/notifications/'.$id.'/read')->assertOk();
        $unread = $this->api($client, 'GET', '/notifications?unread=1')->assertOk()->json('data');
        $this->assertNotContains($id, array_column($unread, 'id'));
    }

    public function test_reporting_and_administrator_review_are_permission_checked(): void
    {
        $client = $this->account();
        $worker = $this->account(true);
        $admin = $this->account(false, true);
        $report = $this->api($client, 'POST', '/reports', [
            'target_type' => 'user', 'target_id' => $worker['id'],
            'reason' => 'Comportement inapproprié', 'details' => 'Signalement fictif de test.',
        ])->assertCreated()->json('data');
        $this->api($worker, 'GET', '/admin/reports')->assertForbidden();
        $this->api($client, 'PATCH', '/admin/reports/'.$report['id'], ['status' => 'reviewed', 'action' => 'warn'])->assertForbidden();
        $this->api($admin, 'GET', '/admin/reports')->assertOk()->assertJsonCount(1, 'data');
        $this->api($admin, 'PATCH', '/admin/reports/'.$report['id'], [
            'status' => 'reviewed', 'action' => 'warn', 'notes' => 'Avertissement fictif.',
        ])->assertOk();
        $this->api($admin, 'GET', '/admin/overview')->assertOk()->assertJsonStructure(['data' => ['users', 'tasks', 'reports', 'disputes']]);
    }

    public function test_suspension_revokes_tokens_and_prevents_login_without_self_suspension(): void
    {
        $worker = $this->account(true);
        $admin = $this->account(false, true);
        $this->api($worker, 'PATCH', '/admin/users/'.$admin['id'], ['suspended' => true])->assertForbidden();
        $self = $this->api($admin, 'PATCH', '/admin/users/'.$admin['id'], ['suspended' => true]);
        $this->assertContains($self->status(), [403, 422]);
        $this->api($admin, 'PATCH', '/admin/users/'.$worker['id'], ['suspended' => true])->assertOk();
        $this->assertSame(0, User::findOrFail($worker['id'])->tokens()->count());
        $this->api($worker, 'GET', '/me')->assertUnauthorized();
        $response = $this->api(null, 'POST', '/auth/login', [
            'email' => $worker['user']['email'], 'password' => 'TaskDemo2026!',
        ]);
        $this->assertContains($response->status(), [401, 403, 422]);
        $this->api($admin, 'PATCH', '/admin/users/'.$worker['id'], ['suspended' => false])->assertOk();
        $this->api(null, 'POST', '/auth/login', [
            'email' => $worker['user']['email'], 'password' => 'TaskDemo2026!',
        ])->assertOk();
    }
}
