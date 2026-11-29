<?php

use Illuminate\Foundation\Inspiring;
use Illuminate\Support\Facades\Artisan;

Artisan::command('inspire', function () {
    $this->comment(Inspiring::quote());
})->purpose('Display an inspiring quote');

Artisan::command('task:escalate-cancellations', function () {
    $count = 0;
    \Illuminate\Support\Facades\DB::transaction(function () use (&$count) {
        $rows = \Illuminate\Support\Facades\DB::table('task_cancellations')->where('status', 'pending')->where('created_at', '<=', now()->subHours(48))->lockForUpdate()->get();
        foreach ($rows as $c) {
            $task = \App\Services\Domain::find('tasks', $c->task_id);
            if (!in_array($task->status, ['assigned', 'in_progress'])) continue;
            \Illuminate\Support\Facades\DB::table('task_cancellations')->where('id', $c->id)->update(['status'=>'escalated','updated_at'=>now()]);
            \Illuminate\Support\Facades\DB::table('tasks')->where('id', $task->id)->update(['status'=>'disputed','updated_at'=>now()]);
            \Illuminate\Support\Facades\DB::table('disputes')->insert(['task_id'=>$task->id,'opened_by'=>$c->requested_by,'reason'=>'Demande sans réponse après 48 heures : '.$c->reason,'status'=>'open','created_at'=>now(),'updated_at'=>now()]);
            foreach ([$task->client_id, $task->worker_id] as $uid) \App\Services\Domain::notify($uid, 'dispute_opened', 'Demande transmise à la modération', 'La demande d’annulation n’a pas reçu de réponse après 48 heures.', 'task', $task->id);
            $count++;
        }
    });
    $this->info($count.' demande(s) transmise(s) à la modération.');
})->purpose('Escalate unanswered task cancellations after 48 hours');

\Illuminate\Support\Facades\Schedule::command('task:escalate-cancellations')->hourly();
