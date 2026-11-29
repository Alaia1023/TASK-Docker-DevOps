<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration {
    public function up(): void
    {
        Schema::table('users', function (Blueprint $table) {
            $table->string('phone', 40)->nullable();
            $table->boolean('is_worker')->default(false);
            $table->boolean('is_admin')->default(false);
            $table->text('skills')->nullable();
            $table->text('experience')->nullable();
            $table->text('bio')->nullable();
            $table->string('location')->nullable();
            $table->string('avatar_url', 2048)->nullable();
            $table->string('portfolio_url', 2048)->nullable();
            $table->string('theme')->default('light');
            $table->timestamp('suspended_at')->nullable();
        });
        Schema::create('personal_access_tokens', function (Blueprint $table) {
            $table->id(); $table->morphs('tokenable'); $table->text('name');
            $table->string('token', 64)->unique(); $table->text('abilities')->nullable();
            $table->timestamp('last_used_at')->nullable(); $table->timestamp('expires_at')->nullable()->index();
            $table->timestamps();
        });
        Schema::create('tasks', function (Blueprint $t) {
            $t->id(); $t->foreignId('client_id')->constrained('users');
            $t->foreignId('worker_id')->nullable()->constrained('users');
            $t->string('title', 160); $t->text('description'); $t->string('category', 100);
            $t->decimal('budget', 10, 2); $t->string('location'); $t->date('deadline');
            $t->string('status')->default('open')->index(); $t->timestamp('removed_at')->nullable(); $t->timestamps();
        });
        Schema::create('offers', function (Blueprint $t) {
            $t->id(); $t->foreignId('task_id')->constrained()->cascadeOnDelete();
            $t->foreignId('worker_id')->constrained('users'); $t->decimal('amount', 10, 2);
            $t->text('message'); $t->string('status')->default('pending'); $t->timestamps();
            $t->unique(['task_id', 'worker_id']);
        });
        Schema::create('services', function (Blueprint $t) {
            $t->id(); $t->foreignId('worker_id')->constrained('users');
            $t->string('title', 160); $t->text('description'); $t->string('category', 100);
            $t->decimal('price', 10, 2); $t->string('location'); $t->unsignedInteger('views')->default(0);
            $t->timestamp('removed_at')->nullable(); $t->timestamps();
        });
        Schema::create('conversations', function (Blueprint $t) {
            $t->id(); $t->foreignId('task_id')->nullable()->unique()->constrained()->cascadeOnDelete();
            $t->foreignId('service_id')->nullable()->constrained()->nullOnDelete();
            $t->foreignId('client_id')->constrained('users'); $t->foreignId('worker_id')->constrained('users'); $t->timestamps();
        });
        Schema::create('interests', function (Blueprint $t) {
            $t->id(); $t->foreignId('service_id')->constrained()->cascadeOnDelete();
            $t->foreignId('client_id')->constrained('users'); $t->text('message')->nullable();
            $t->string('status')->default('pending');
            $t->foreignId('conversation_id')->nullable()->constrained()->nullOnDelete(); $t->timestamps();
            $t->unique(['service_id', 'client_id']);
        });
        Schema::create('messages', function (Blueprint $t) {
            $t->id(); $t->foreignId('conversation_id')->constrained()->cascadeOnDelete();
            $t->foreignId('sender_id')->constrained('users'); $t->text('body');
            $t->timestamp('removed_at')->nullable(); $t->timestamps();
            $t->index(['conversation_id', 'id']);
        });
        Schema::create('task_cancellations', function (Blueprint $t) {
            $t->id(); $t->foreignId('task_id')->constrained()->cascadeOnDelete();
            $t->foreignId('requested_by')->constrained('users'); $t->text('reason');
            $t->string('status')->default('pending'); $t->timestamps();
        });
        Schema::create('disputes', function (Blueprint $t) {
            $t->id(); $t->foreignId('task_id')->constrained()->cascadeOnDelete();
            $t->foreignId('opened_by')->constrained('users'); $t->text('reason'); $t->string('status')->default('open');
            $t->string('resolution')->nullable(); $t->text('notes')->nullable();
            $t->foreignId('resolved_by')->nullable()->constrained('users'); $t->timestamps();
        });
        Schema::create('reviews', function (Blueprint $t) {
            $t->id(); $t->foreignId('task_id')->constrained()->cascadeOnDelete();
            $t->foreignId('author_id')->constrained('users'); $t->foreignId('target_user_id')->constrained('users');
            $t->unsignedTinyInteger('rating'); $t->text('comment')->nullable();
            $t->timestamp('removed_at')->nullable(); $t->timestamps(); $t->unique(['task_id', 'author_id']);
        });
        Schema::create('notifications', function (Blueprint $t) {
            $t->id(); $t->foreignId('user_id')->constrained()->cascadeOnDelete(); $t->string('type');
            $t->string('title'); $t->text('body'); $t->string('target_type')->nullable();
            $t->unsignedBigInteger('target_id')->nullable(); $t->timestamp('read_at')->nullable(); $t->timestamps();
        });
        Schema::create('favorites', function (Blueprint $t) {
            $t->id(); $t->foreignId('user_id')->constrained()->cascadeOnDelete();
            $t->string('type'); $t->unsignedBigInteger('target_id'); $t->timestamps();
            $t->unique(['user_id', 'type', 'target_id']);
        });
        Schema::create('blocks', function (Blueprint $t) {
            $t->id(); $t->foreignId('user_id')->constrained()->cascadeOnDelete();
            $t->foreignId('blocked_user_id')->constrained('users')->cascadeOnDelete(); $t->timestamps();
            $t->unique(['user_id', 'blocked_user_id']);
        });
        Schema::create('reports', function (Blueprint $t) {
            $t->id(); $t->foreignId('reporter_id')->constrained('users');
            $t->string('target_type'); $t->unsignedBigInteger('target_id');
            $t->foreignId('target_user_id')->constrained('users'); $t->string('reason', 250);
            $t->text('details')->nullable(); $t->string('status')->default('pending');
            $t->string('action')->nullable(); $t->text('notes')->nullable();
            $t->foreignId('reviewed_by')->nullable()->constrained('users'); $t->timestamps();
        });
        Schema::create('audit_logs', function (Blueprint $t) {
            $t->id(); $t->foreignId('admin_id')->constrained('users'); $t->string('action');
            $t->string('target_type'); $t->unsignedBigInteger('target_id'); $t->text('details')->nullable(); $t->timestamps();
        });
    }

    public function down(): void
    {
        foreach (['audit_logs','reports','blocks','favorites','notifications','reviews','disputes','task_cancellations','messages','interests','conversations','services','offers','tasks','personal_access_tokens'] as $name) Schema::dropIfExists($name);
        Schema::table('users', function (Blueprint $t) { $t->dropColumn(['phone','is_worker','is_admin','skills','experience','bio','location','avatar_url','portfolio_url','theme','suspended_at']); });
    }
};
