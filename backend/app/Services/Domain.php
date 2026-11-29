<?php

namespace App\Services;

use App\Models\User;
use Illuminate\Support\Facades\DB;

/** Shared resource serialization and small authorization invariants. */
class Domain
{
    public static function find(string $table, int $id): object
    {
        $row = DB::table($table)->where('id', $id)->first();
        abort_unless($row, 404, 'Ressource introuvable.'); return $row;
    }

    public static function requireWorker(User $user): void { abort_unless($user->is_worker, 403, 'Activez votre profil travailleur.'); }
    public static function requireAdmin(User $user): void { abort_unless($user->is_admin, 403, 'Accès administrateur requis.'); }
    public static function participant(object $task, int $id): void { abort_unless((int)$task->client_id === $id || (int)$task->worker_id === $id, 403, 'Vous ne participez pas à cette tâche.'); }

    public static function blocked(int $a, int $b): bool
    {
        return DB::table('blocks')->where(fn($q) => $q->where('user_id', $a)->where('blocked_user_id', $b))
            ->orWhere(fn($q) => $q->where('user_id', $b)->where('blocked_user_id', $a))->exists();
    }
    public static function blockedIds(int $id): array
    {
        return DB::table('blocks')->where('user_id', $id)->pluck('blocked_user_id')->merge(DB::table('blocks')->where('blocked_user_id', $id)->pluck('user_id'))->unique()->values()->all();
    }
    public static function notify(int $userId, string $type, string $title, string $body, ?string $targetType=null, ?int $targetId=null): void
    {
        DB::table('notifications')->insert(['user_id'=>$userId,'type'=>$type,'title'=>$title,'body'=>$body,'target_type'=>$targetType,'target_id'=>$targetId,'created_at'=>now(),'updated_at'=>now()]);
    }
    public static function user(int $id, bool $private=false): array
    {
        $row=self::find('users',$id);
        $ratings=DB::table('reviews')->where('target_user_id',$id)->whereNull('removed_at');
        $upheld=DB::table('reports')->where('target_user_id',$id)->where('status','reviewed')->whereNotIn('action',['none'])->count();
        $pending=DB::table('reports')->where('target_user_id',$id)->where('status','pending')->count();
        $data=['id'=>$row->id,'name'=>$row->name,'is_worker'=>(bool)$row->is_worker,'is_admin'=>(bool)$row->is_admin,'skills'=>$row->skills,'experience'=>$row->experience,'bio'=>$row->bio,'location'=>$row->location,'avatar_url'=>$row->avatar_url,'portfolio_url'=>$row->portfolio_url,'theme'=>$row->theme,'rating_average'=>round((float)(clone $ratings)->avg('rating'),2),'rating_count'=>(clone $ratings)->count(),'risk_score'=>min(100,$upheld*20+min($pending,5)*2),'risk_explanation'=>['upheld_reports'=>$upheld,'pending_reports'=>$pending,'method'=>'20 points par signalement confirmé, 2 par signalement en attente (maximum 10), score plafonné à 100. Indicateur de modération, pas une prédiction.']];
        if($private) $data+=['email'=>$row->email,'phone'=>$row->phone,'suspended_at'=>$row->suspended_at];
        return $data;
    }
    public static function offer(object|int $value): array
    {
        $o=is_int($value)?self::find('offers',$value):$value;
        return (array)$o+['worker'=>self::user($o->worker_id)];
    }
    public static function task(object|int $value, int $viewer, bool $detail=false): array
    {
        $t=is_int($value)?self::find('tasks',$value):$value;
        $data=(array)$t+['client'=>self::user($t->client_id),'worker'=>$t->worker_id?self::user($t->worker_id):null,'offers_count'=>DB::table('offers')->where('task_id',$t->id)->whereIn('status',['pending','accepted'])->count(),'is_favorite'=>self::favorite($viewer,'task',$t->id)];
        if($detail){
            $q=DB::table('offers')->where('task_id',$t->id);
            if((int)$t->client_id!==$viewer) $q->where('worker_id',$viewer);
            $data['offers']=$q->orderByDesc('id')->get()->map(fn($o)=>self::offer($o))->all();
            $own=DB::table('offers')->where('task_id',$t->id)->where('worker_id',$viewer)->first();
            $data['my_offer']=$own?self::offer($own):null;
            $data['conversation_id']=((int)$t->client_id===$viewer||(int)$t->worker_id===$viewer)?DB::table('conversations')->where('task_id',$t->id)->value('id'):null;
            $data['cancellation']=((int)$t->client_id===$viewer||(int)$t->worker_id===$viewer)?DB::table('task_cancellations')->where('task_id',$t->id)->where('status','pending')->first():null;
            $data['reviews']=DB::table('reviews')->where('task_id',$t->id)->whereNull('removed_at')->get()->map(fn($r)=>(array)$r+['author'=>self::user($r->author_id)])->all();
        }
        return $data;
    }
    public static function service(object|int $value,int $viewer): array
    {
        $s=is_int($value)?self::find('services',$value):$value;
        return (array)$s+['worker'=>self::user($s->worker_id),'is_favorite'=>self::favorite($viewer,'service',$s->id)];
    }
    public static function interest(object|int $value): array
    {
        $i=is_int($value)?self::find('interests',$value):$value;
        return (array)$i+['service'=>(array)self::find('services',$i->service_id),'requester'=>self::user($i->client_id),'client'=>self::user($i->client_id)];
    }
    public static function favorite(int $user,string $type,int $id): bool { return DB::table('favorites')->where(['user_id'=>$user,'type'=>$type,'target_id'=>$id])->exists(); }
    public static function conversation(object $c,int $viewer): array
    {
        $title=$c->task_id?DB::table('tasks')->where('id',$c->task_id)->value('title'):DB::table('services')->where('id',$c->service_id)->value('title');
        return (array)$c+['title'=>$title??'Conversation','other_user'=>self::user((int)$c->client_id===$viewer?$c->worker_id:$c->client_id),'last_message'=>DB::table('messages')->where('conversation_id',$c->id)->whereNull('removed_at')->orderByDesc('id')->first()];
    }
}
