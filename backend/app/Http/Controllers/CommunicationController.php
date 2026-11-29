<?php
namespace App\Http\Controllers;

use App\Services\Domain;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class CommunicationController extends Controller
{
    private function participant(int $id,int $uid): object
    {
        $c=Domain::find('conversations',$id);
        abort_unless((int)$c->client_id===$uid||(int)$c->worker_id===$uid,403,'Conversation privée.');return $c;
    }
    public function conversations(Request $r)
    {
        $uid=$r->user()->id;
        $rows=DB::table('conversations')->where(fn($q)=>$q->where('client_id',$uid)->orWhere('worker_id',$uid))->orderByDesc('updated_at')->limit(100)->get();
        return response()->json(['data'=>$rows->map(fn($c)=>Domain::conversation($c,$uid))->all()]);
    }
    public function messages(Request $r,int $id)
    {
        $this->participant($id,$r->user()->id);$r->validate(['after_id'=>'nullable|integer|min:0']);
        $q=DB::table('messages')->where('conversation_id',$id);
        if($r->filled('after_id'))$rows=$q->where('id','>',$r->integer('after_id'))->orderBy('id')->limit(100)->get();
        else $rows=$q->orderByDesc('id')->limit(100)->get()->reverse()->values();
        return response()->json(['data'=>$rows->map(fn($m)=>(array)$m+['body'=>$m->removed_at?'[Message retiré par la modération]':$m->body,'sender'=>Domain::user($m->sender_id)])->all()]);
    }
    public function sendMessage(Request $r,int $id)
    {
        $c=$this->participant($id,$r->user()->id);$uid=$r->user()->id;
        $other=(int)$c->client_id===$uid?$c->worker_id:$c->client_id;
        abort_if(Domain::blocked($uid,$other),403,'Vous ne pouvez pas écrire à cet utilisateur.');
        abort_if(Domain::find('users',$other)->suspended_at,403,'Ce compte est indisponible.');
        $v=$r->validate(['body'=>'required|string|min:1|max:5000']);
        abort_if(trim($v['body'])==='',422,'Un message ne peut pas être vide.');
        $mid=DB::transaction(function()use($id,$uid,$other,$v){
            $mid=DB::table('messages')->insertGetId(['conversation_id'=>$id,'sender_id'=>$uid,'body'=>trim($v['body']),'created_at'=>now(),'updated_at'=>now()]);
            DB::table('conversations')->where('id',$id)->update(['updated_at'=>now()]);
            Domain::notify($other,'new_message','Nouveau message',mb_substr($v['body'],0,140),'conversation',$id);return $mid;
        });
        return response()->json(['data'=>(array)Domain::find('messages',$mid)+['sender'=>Domain::user($uid)]],201);
    }
    public function notifications(Request $r)
    {
        $q=DB::table('notifications')->where('user_id',$r->user()->id);
        if($r->boolean('unread'))$q->whereNull('read_at');
        return response()->json(['data'=>$q->orderByDesc('id')->limit(100)->get()->all()]);
    }
    public function readNotification(Request $r,int $id)
    {
        $n=Domain::find('notifications',$id);abort_unless((int)$n->user_id===$r->user()->id,403);
        DB::table('notifications')->where('id',$id)->update(['read_at'=>now(),'updated_at'=>now()]);
        return response()->json(['data'=>Domain::find('notifications',$id)]);
    }
}
