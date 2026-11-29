<?php

namespace Tests\Feature;

use App\Models\User;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;

class IdentityAndAccessTest extends TaskApiTestCase
{
    public function test_registration_cannot_grant_administrator_privileges_or_expose_passwords(): void
    {
        $payload = [
            'name' => 'Profil de test',
            'email' => 'new@task.test',
            'password' => 'TaskDemo2026!',
            'password_confirmation' => 'TaskDemo2026!',
            'is_admin' => true,
        ];
        $this->api(null, 'POST', '/auth/register', $payload)->assertUnprocessable()->assertJsonValidationErrors('is_admin');
        unset($payload['is_admin']);
        $response = $this->api(null, 'POST', '/auth/register', $payload)->assertCreated();
        $user = User::findOrFail($response->json('data.user.id'));

        $this->assertFalse((bool) $user->is_admin);
        $this->assertNotSame('TaskDemo2026!', $user->getRawOriginal('password'));
        $this->assertArrayNotHasKey('password', $response->json('data.user'));
        $this->assertArrayNotHasKey('remember_token', $response->json('data.user'));
        $account = $response->json('data');
        $this->api($account, 'GET', '/admin/overview')->assertForbidden();
        $this->api($account, 'PATCH', '/me', ['is_admin' => true])->assertUnprocessable()->assertJsonValidationErrors('is_admin');
        $this->assertFalse((bool) $user->refresh()->is_admin);
    }

    public function test_login_validates_credentials_and_logout_revokes_the_current_token(): void
    {
        $account = $this->account();
        $wrong = $this->api(null, 'POST', '/auth/login', [
            'email' => $account['user']['email'], 'password' => 'wrong-password',
        ]);
        $this->assertContains($wrong->status(), [401, 422]);
        $login = $this->api(null, 'POST', '/auth/login', [
            'email' => $account['user']['email'], 'password' => 'TaskDemo2026!',
        ])->assertOk()->json('data');
        $this->api($login, 'GET', '/me')->assertOk()->assertJsonPath('data.email', $account['user']['email']);
        $this->api($login, 'POST', '/auth/logout')->assertOk();
        $this->api($login, 'GET', '/me')->assertUnauthorized();
        // The registration session is a separate device token and remains valid.
        $this->api($account, 'GET', '/me')->assertOk();
    }

    public function test_anonymous_requests_and_duplicate_registration_are_rejected(): void
    {
        $this->api(null, 'GET', '/me')->assertUnauthorized();
        $this->api(null, 'POST', '/tasks', [])->assertUnauthorized();
        $account = $this->account();
        $this->api(null, 'POST', '/auth/register', [
            'name' => 'Doublon', 'email' => $account['user']['email'],
            'password' => 'TaskDemo2026!', 'password_confirmation' => 'TaskDemo2026!',
        ])->assertUnprocessable()->assertJsonValidationErrors('email');
    }

    public function test_worker_activation_requires_a_profile_and_does_not_change_the_account(): void
    {
        $client = $this->account();
        $this->api($client, 'PATCH', '/me', ['is_worker' => true])->assertUnprocessable();
        $this->api($client, 'PATCH', '/me', [
            'is_worker' => true, 'skills' => 'Électricité', 'bio' => 'Expérience de réparation.',
            'theme' => 'dark',
        ])->assertOk()->assertJsonPath('data.id', $client['id'])->assertJsonPath('data.is_worker', true);
        $this->api($client, 'GET', '/me')->assertOk()->assertJsonPath('data.theme', 'dark');
    }

    public function test_avatar_upload_rejects_non_images_and_stores_a_valid_image(): void
    {
        Storage::fake('public');
        $client = $this->account();
        $this->api($client, 'POST', '/me/avatar', [
            'image' => UploadedFile::fake()->create('payload.txt', 2, 'text/plain'),
        ])->assertUnprocessable();
        // A real minimal PNG avoids requiring GD to fabricate an image.
        $png = base64_decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+j3u0AAAAASUVORK5CYII=');
        $image = UploadedFile::fake()->createWithContent('avatar.png', $png);
        $this->api($client, 'POST', '/me/avatar', ['image' => $image])
            ->assertOk()->assertJsonStructure(['data' => ['avatar_url']]);
        $this->assertNotEmpty(User::findOrFail($client['id'])->avatar_url);
    }
}
