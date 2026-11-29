<?php
namespace App\Http\Controllers;

use App\Services\Domain;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class TaskController extends Controller
{
    private function visible(int $id,int $user): object
    {
        $t=Domain::find('tasks',$id);
        abort_if($t->removed_at,404);
        abort_if($t->status==='draft'&&(int)$t->client_id!==$user,404);
        abort_if(Domain::blocked($user,$t->client_id),403,'Interaction indisponible.');
        return $t;
    }
    private function owned(int $id,int $user): object
    {
        $t=Domain::find('tasks',$id);abort_unless((int)$t->client_id===$user,403,'Seul le client peut effectuer cette action.');return $t;
    }
    private function payload(Request $r,bool $update=false): array
    {
        $req=$update?'sometimes|required':'required';
        return $r->validate(['title'=>$req.'|string|min:3|max:160','description'=>$req.'|string|min:10|max:10000','category'=>$req.'|string|max:100','budget'=>$req.'|numeric|min:1|max:100000','location'=>$req.'|string|max:255','deadline'=>$req.'|date|after_or_equal:today','status'=>'sometimes|in:draft,open']);
    }
    public function index(Request $r)
    {
        $uid=$r->user()->id;$q=DB::table('tasks')->whereNull('removed_at')->whereNotIn('client_id',Domain::blockedIds($uid))->whereNotIn('client_id',DB::table('users')->whereNotNull('suspended_at')->select('id'));
        $q->where(fn($x)=>$x->where('status','!=','draft')->orWhere('client_id',$uid));
        if($r->boolean('mine')) $q->where(fn($x)=>$x->where('client_id',$uid)->orWhere('worker_id',$uid));
        if($r->boolean('favorites')) $q->whereIn('id',DB::table('favorites')->where(['user_id'=>$uid,'type'=>'task'])->select('target_id'));
        if($search=$r->query('search')) $q->where(fn($x)=>$x->where('title','like','%'.$search.'%')->orWhere('description','like','%'.$search.'%'));
        foreach(['category','status'] as $key) if($r->filled($key)) $q->where($key,$r->query($key));
        if($r->filled('location')) $q->where('location','like','%'.$r->query('location').'%');
        if($r->filled('min_budget')) $q->where('budget','>=',(float)$r->query('min_budget'));
        if($r->filled('max_budget')) $q->where('budget','<=',(float)$r->query('max_budget'));
        return response()->json(['data'=>$q->orderByDesc('id')->limit(100)->get()->map(fn($t)=>Domain::task($t,$uid))->all()]);
    }
    public function store(Request $r)
    {
        $v=$this->payload($r);$v+=['status'=>'open','client_id'=>$r->user()->id,'created_at'=>now(),'updated_at'=>now()];
        $id=DB::table('tasks')->insertGetId($v);
        if($v['status']==='open') DB::table('users')->where('is_worker',true)->where('id','!=',$r->user()->id)->whereNull('suspended_at')->limit(100)->get()->each(function($u)use($id,$v,$r){if(!Domain::blocked($u->id,$r->user()->id))Domain::notify($u->id,'task_open','Nouvelle tâche',$v['title'],'task',$id);});
        return response()->json(['data'=>Domain::task($id,$r->user()->id,true)],201);
    }
    public function show(Request $r,int $id){$t=$this->visible($id,$r->user()->id);return response()->json(['data'=>Domain::task($t,$r->user()->id,true)]);}
    public function update(Request $r,int $id)
    {
        $t=$this->owned($id,$r->user()->id);
        abort_unless(in_array($t->status,['draft','open','in_discussion']),409,'Une tâche attribuée ne peut plus être modifiée.');
        $v=$this->payload($r,true);
        if($t->status==='in_discussion'&&($v['status']??null)==='open') unset($v['status']);
        DB::table('tasks')->where('id',$id)->update($v+['updated_at'=>now()]);
        return response()->json(['data'=>Domain::task($id,$r->user()->id,true)]);
    }
    public function destroy(Request $r,int $id)
    {
        $t=$this->owned($id,$r->user()->id);abort_unless(in_array($t->status,['draft','open']),409,'Cette tâche ne peut plus être supprimée.');
        DB::table('tasks')->where('id',$id)->update(['removed_at'=>now(),'updated_at'=>now()]);
        return response()->json(['data'=>['message'=>'Tâche supprimée.']]);
    }
    public function offer(Request $r,int $id)
    {
        Domain::requireWorker($r->user());$uid=$r->user()->id;$t=$this->visible($id,$uid);
        abort_if((int)$t->client_id===$uid,403,'Vous ne pouvez pas candidater à votre propre tâche.');
        $v=$r->validate(['amount'=>'required|numeric|min:1|max:100000','message'=>'required|string|min:5|max:5000']);
        $offerId=DB::transaction(function()use($id,$uid,$v){
            $t=DB::table('tasks')->where('id',$id)->lockForUpdate()->first();
            abort_unless(in_array($t->status,['open','in_discussion']),409,'Cette tâche ne reçoit plus de candidatures.');
            $existing=DB::table('offers')->where(['task_id'=>$id,'worker_id'=>$uid])->first();
            abort_if($existing&&in_array($existing->status,['pending','accepted']),409,'Vous avez déjà candidaté.');
            if($existing){DB::table('offers')->where('id',$existing->id)->update($v+['status'=>'pending','updated_at'=>now()]);$offerId=$existing->id;}
            else $offerId=DB::table('offers')->insertGetId($v+['task_id'=>$id,'worker_id'=>$uid,'status'=>'pending','created_at'=>now(),'updated_at'=>now()]);
            DB::table('tasks')->where('id',$id)->update(['status'=>'in_discussion','updated_at'=>now()]);
            Domain::notify($t->client_id,'new_offer','Nouvelle candidature','Une offre a été envoyée pour '.$t->title,'task',$id);return $offerId;
        });
        return response()->json(['data'=>Domain::offer($offerId)],201);
    }
    public function withdrawOffer(Request $r,int $id)
    {
        $o=Domain::find('offers',$id);abort_unless((int)$o->worker_id===$r->user()->id,403);
        DB::transaction(function()use($o){
            $t=DB::table('tasks')->where('id',$o->task_id)->lockForUpdate()->first();
            $fresh=Domain::find('offers',$o->id);abort_unless($fresh->status==='pending',409,'Une offre sélectionnée nécessite une demande de retrait de mission.');
            DB::table('offers')->where('id',$o->id)->update(['status'=>'withdrawn','updated_at'=>now()]);
            if($t->status==='in_discussion'&&!DB::table('offers')->where('task_id',$t->id)->where('status','pending')->exists())DB::table('tasks')->where('id',$t->id)->update(['status'=>'open','updated_at'=>now()]);
            Domain::notify($t->client_id,'offer_withdrawn','Candidature retirée','Un travailleur a retiré son offre.','task',$t->id);
        });
        return response()->json(['data'=>Domain::offer($id)]);
    }
    public function acceptOffer(Request $r,int $id)
    {
        $uid=$r->user()->id;
        $result=DB::transaction(function()use($id,$uid){
            $o=Domain::find('offers',$id);$t=DB::table('tasks')->where('id',$o->task_id)->lockForUpdate()->first();
            abort_unless((int)$t->client_id===$uid,403);abort_if(Domain::blocked($uid,$o->worker_id),403,'Interaction indisponible.');
            abort_unless($o->status==='pending'&&in_array($t->status,['open','in_discussion'])&&!$t->worker_id,409,'Cette tâche est déjà attribuée ou cette offre est indisponible.');
            $worker=Domain::find('users',$o->worker_id);abort_if($worker->suspended_at||!$worker->is_worker,409,'Ce travailleur est indisponible.');
            $selected=DB::table('tasks')->where('id',$t->id)->whereNull('worker_id')->whereIn('status',['open','in_discussion'])->update(['worker_id'=>$o->worker_id,'status'=>'assigned','updated_at'=>now()]);
            abort_unless($selected===1,409,'Un autre travailleur vient d’être sélectionné.');
            $others=DB::table('offers')->where('task_id',$t->id)->where('id','!=',$id)->where('status','pending')->get();
            DB::table('offers')->where('task_id',$t->id)->where('id','!=',$id)->where('status','pending')->update(['status'=>'rejected','updated_at'=>now()]);
            DB::table('offers')->where('id',$id)->update(['status'=>'accepted','updated_at'=>now()]);
            $cid=DB::table('conversations')->insertGetId(['task_id'=>$t->id,'client_id'=>$uid,'worker_id'=>$o->worker_id,'created_at'=>now(),'updated_at'=>now()]);
            Domain::notify($o->worker_id,'offer_accepted','Votre offre est acceptée',$t->title,'conversation',$cid);
            foreach($others as $other)Domain::notify($other->worker_id,'offer_rejected','Tâche attribuée','Un autre travailleur a été sélectionné pour '.$t->title,'task',$t->id);
            return ['task'=>Domain::task($t->id,$uid,true),'conversation_id'=>$cid];
        });
        return response()->json(['data'=>$result]);
    }
    public function start(Request $r,int $id)
    {
        $t=Domain::find('tasks',$id);Domain::participant($t,$r->user()->id);
        abort_unless(DB::table('tasks')->where('id',$id)->where('status','assigned')->update(['status'=>'in_progress','updated_at'=>now()]),409,'La mission doit être attribuée avant de commencer.');
        Domain::notify((int)$t->client_id===$r->user()->id?$t->worker_id:$t->client_id,'task_started','Mission commencée',$t->title,'task',$id);
        return response()->json(['data'=>Domain::task($id,$r->user()->id,true)]);
    }
    public function complete(Request $r,int $id)
    {
        $t=$this->owned($id,$r->user()->id);
        abort_unless(DB::table('tasks')->where('id',$id)->where('status','in_progress')->update(['status'=>'completed','updated_at'=>now()]),409,'Seule une mission en cours peut être terminée.');
        Domain::notify($t->worker_id,'task_completed','Mission terminée','Vous pouvez maintenant évaluer votre client.','task',$id);
        return response()->json(['data'=>Domain::task($id,$r->user()->id,true)]);
    }
    public function cancel(Request $r,int $id)
    {
        $v=$r->validate(['reason'=>'required|string|min:5|max:3000']);$uid=$r->user()->id;
        $result=DB::transaction(function()use($id,$v,$uid){
            $t=DB::table('tasks')->where('id',$id)->lockForUpdate()->first();abort_unless($t,404);Domain::participant($t,$uid);
            if(in_array($t->status,['draft','open','in_discussion'])){
                abort_unless((int)$t->client_id===$uid,403);
                DB::table('tasks')->where('id',$id)->update(['status'=>'cancelled','updated_at'=>now()]);
                DB::table('offers')->where('task_id',$id)->where('status','pending')->update(['status'=>'rejected','updated_at'=>now()]);
                return Domain::task($id,$uid,true);
            }
            abort_unless(in_array($t->status,['assigned','in_progress']),409,'Cette mission ne peut pas être annulée.');
            abort_if(DB::table('task_cancellations')->where('task_id',$id)->where('status','pending')->exists(),409,'Une demande est déjà en attente.');
            $rid=DB::table('task_cancellations')->insertGetId(['task_id'=>$id,'requested_by'=>$uid,'reason'=>$v['reason'],'status'=>'pending','created_at'=>now(),'updated_at'=>now()]);
            Domain::notify((int)$t->client_id===$uid?$t->worker_id:$t->client_id,'cancellation_requested','Demande d’annulation',$v['reason'],'task',$id);
            return (array)Domain::find('task_cancellations',$rid);
        });return response()->json(['data'=>$result]);
    }
    public function respondCancellation(Request $r,int $id)
    {
        $v=$r->validate(['accept'=>'required|boolean']);$uid=$r->user()->id;
        $tid=DB::transaction(function()use($id,$v,$uid){
            $c=DB::table('task_cancellations')->where('id',$id)->lockForUpdate()->first();abort_unless($c,404);
            $t=Domain::find('tasks',$c->task_id);Domain::participant($t,$uid);abort_if((int)$c->requested_by===$uid,403,'Seule l’autre partie peut répondre.');
            abort_unless($c->status==='pending'&&in_array($t->status,['assigned','in_progress']),409,'Cette demande est déjà traitée.');
            DB::table('task_cancellations')->where('id',$id)->update(['status'=>$v['accept']?'accepted':'rejected','updated_at'=>now()]);
            DB::table('tasks')->where('id',$t->id)->update(['status'=>$v['accept']?'cancelled':'disputed','updated_at'=>now()]);
            if(!$v['accept'])DB::table('disputes')->insert(['task_id'=>$t->id,'opened_by'=>$c->requested_by,'reason'=>$c->reason,'status'=>'open','created_at'=>now(),'updated_at'=>now()]);
            Domain::notify($c->requested_by,'cancellation_response','Réponse à votre demande',$v['accept']?'Annulation acceptée.':'Annulation refusée : un litige est ouvert.','task',$t->id);return $t->id;
        });return response()->json(['data'=>Domain::task($tid,$uid,true)]);
    }
    public function dispute(Request $r,int $id)
    {
        $v=$r->validate(['reason'=>'required|string|min:5|max:5000']);$uid=$r->user()->id;
        $did=DB::transaction(function()use($id,$v,$uid){
            $t=DB::table('tasks')->where('id',$id)->lockForUpdate()->first();abort_unless($t,404);Domain::participant($t,$uid);
            abort_unless(in_array($t->status,['assigned','in_progress']),409,'Cette mission ne peut pas faire l’objet d’un nouveau litige.');
            $did=DB::table('disputes')->insertGetId(['task_id'=>$id,'opened_by'=>$uid,'reason'=>$v['reason'],'status'=>'open','created_at'=>now(),'updated_at'=>now()]);
            DB::table('tasks')->where('id',$id)->update(['status'=>'disputed','updated_at'=>now()]);
            DB::table('task_cancellations')->where('task_id',$id)->where('status','pending')->update(['status'=>'escalated','updated_at'=>now()]);
            Domain::notify((int)$t->client_id===$uid?$t->worker_id:$t->client_id,'dispute_opened','Litige ouvert',$v['reason'],'task',$id);return $did;
        });return response()->json(['data'=>Domain::find('disputes',$did)],201);
    }
    public function review(Request $r,int $id)
    {
        $v=$r->validate(['rating'=>'required|integer|between:1,5','comment'=>'nullable|string|max:3000']);$uid=$r->user()->id;
        $rid=DB::transaction(function()use($id,$uid,$v){
            $t=DB::table('tasks')->where('id',$id)->lockForUpdate()->first();abort_unless($t,404);Domain::participant($t,$uid);
            abort_unless(in_array($t->status,['completed','reviewed']),409,'La mission doit être terminée avant une évaluation.');
            abort_if(DB::table('reviews')->where(['task_id'=>$id,'author_id'=>$uid])->exists(),409,'Vous avez déjà évalué cette mission.');
            $target=(int)$t->client_id===$uid?$t->worker_id:$t->client_id;
            $rid=DB::table('reviews')->insertGetId($v+['task_id'=>$id,'author_id'=>$uid,'target_user_id'=>$target,'created_at'=>now(),'updated_at'=>now()]);
            DB::table('tasks')->where('id',$id)->update(['status'=>'reviewed','updated_at'=>now()]);
            Domain::notify($target,'review_received','Nouvelle évaluation','Une évaluation a été publiée pour '.$t->title,'task',$id);return $rid;
        });return response()->json(['data'=>Domain::find('reviews',$rid)],201);
    }
    public function favorite(Request $r)
    {
        $v=$r->validate(['type'=>'required|in:task,service','id'=>'required|integer|min:1']);$uid=$r->user()->id;
        $target=Domain::find($v['type']==='task'?'tasks':'services',$v['id']);
        abort_if($target->removed_at,404);
        if($v['type']==='task')$this->visible($v['id'],$uid);
        else abort_if(Domain::blocked($uid,$target->worker_id),403);
        $key=['user_id'=>$uid,'type'=>$v['type'],'target_id'=>$v['id']];
        $exists=DB::table('favorites')->where($key)->exists();
        if($exists)DB::table('favorites')->where($key)->delete();else DB::table('favorites')->insert($key+['created_at'=>now(),'updated_at'=>now()]);
        return response()->json(['data'=>['is_favorite'=>!$exists]]);
    }
    /** Re-publish a closed brief as a fresh draft, without rewriting its history. */
    public function reopen(Request $r,int $id)
    {
        $uid=$r->user()->id;
        $newId=DB::transaction(function()use($id,$uid){
            $t=DB::table('tasks')->where('id',$id)->lockForUpdate()->first();
            abort_unless($t,404);
            abort_unless((int)$t->client_id===$uid,403,'Seul le client peut republier cette tâche.');
            abort_if($t->removed_at,404,'Cette tâche a été retirée.');
            abort_unless(in_array($t->status,['cancelled','completed','reviewed']),409,'Seule une tâche clôturée peut être republiée.');
            return DB::table('tasks')->insertGetId([
                'client_id'=>$uid,'worker_id'=>null,'title'=>$t->title,'description'=>$t->description,
                'category'=>$t->category,'budget'=>$t->budget,'location'=>$t->location,
                'deadline'=>max($t->deadline,now()->addDays(7)->toDateString()),'status'=>'draft',
                'created_at'=>now(),'updated_at'=>now(),
            ]);
        });
        return response()->json(['data'=>Domain::task($newId,$uid,true)],201);
    }
}
