<?php

namespace Tests\Feature;

use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Testing\TestResponse;
use Tests\TestCase;

/** Shared API fixtures are fictional and are created through the public endpoints. */
abstract class TaskApiTestCase extends TestCase
{
    use RefreshDatabase;

    private int $accountSequence = 0;

    protected function api(?array $account, string $method, string $path, array $payload = []): TestResponse
    {
        // A test may act as several people. Clear the guard between HTTP requests,
        // so it re-authenticates the Bearer token rather than retaining the last user.
        $this->app['auth']->forgetGuards();

        $this->withHeaders([
            'Accept' => 'application/json',
            'Authorization' => $account ? 'Bearer '.$account['token'] : '',
        ]);
        if (array_filter($payload, fn ($value) => $value instanceof \Illuminate\Http\UploadedFile)) {
            return $this->post('/api'.$path, $payload);
        }

        return $this->json($method, '/api'.$path, $payload);
    }

    protected function account(bool $worker = false, bool $admin = false): array
    {
        $index = ++$this->accountSequence;
        $response = $this->api(null, 'POST', '/auth/register', [
            'name' => 'Compte test '.$index,
            'email' => 'fixture'.$index.'@task.test',
            'password' => 'TaskDemo2026!',
            'password_confirmation' => 'TaskDemo2026!',
            'is_worker' => $worker,
            'skills' => $worker ? 'Bricolage et informatique' : null,
            'bio' => $worker ? 'Profil fictif pour les tests des parcours.' : null,
            'location' => 'Paris',
        ])->assertCreated()->assertJsonStructure(['data' => ['token', 'user' => ['id', 'name', 'email', 'is_worker']]]);

        $account = $response->json('data');
        $account['id'] = $account['user']['id'];
        if ($admin) {
            User::findOrFail($account['id'])->forceFill(['is_admin' => true])->save();
        }

        return $account;
    }

    protected function task(array $client, array $overrides = []): array
    {
        return $this->api($client, 'POST', '/tasks', array_merge([
            'title' => 'Installer une étagère',
            'description' => 'Fixer solidement une étagère dans le salon.',
            'category' => 'Bricolage',
            'budget' => 90,
            'location' => 'Paris',
            'deadline' => now()->addDays(10)->toDateString(),
            'status' => 'open',
        ], $overrides))->assertCreated()->json('data');
    }

    protected function offer(array $worker, array $task, float $amount = 75): array
    {
        return $this->api($worker, 'POST', '/tasks/'.$task['id'].'/offers', [
            'amount' => $amount,
            'message' => 'Disponible et équipé pour cette intervention.',
        ])->assertCreated()->json('data');
    }

    protected function assigned(array $client, array $worker): array
    {
        $task = $this->task($client);
        $offer = $this->offer($worker, $task);
        $selection = $this->api($client, 'POST', '/offers/'.$offer['id'].'/accept')
            ->assertOk()->assertJsonPath('data.task.status', 'assigned')->json('data');

        return [$selection['task'], $selection['conversation_id'], $offer];
    }

    protected function service(array $worker): array
    {
        return $this->api($worker, 'POST', '/services', [
            'title' => 'Montage de meubles',
            'description' => 'Un service fictif de montage de meubles sur rendez-vous.',
            'category' => 'Bricolage',
            'price' => 60,
            'location' => 'Paris',
        ])->assertCreated()->json('data');
    }
}
