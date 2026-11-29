<?php
namespace App\Http\Controllers;

use App\Models\User;
use App\Services\Domain;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Storage;
use Illuminate\Validation\ValidationException;

class AuthController extends Controller
{
    public function register(Request $r)
    {
        if(is_string($r->email)) $r->merge(['email'=>strtolower(trim($r->email))]);
        $v=$r->validate([
            'name'=>'required|string|min:2|max:120','email'=>'required|email|max:254|unique:users,email',
            'phone'=>'nullable|string|max:40','password'=>'required|string|min:10|max:128|confirmed',
            'is_worker'=>'sometimes|boolean','skills'=>'nullable|string|max:2000','bio'=>'nullable|string|max:3000',
            'experience'=>'nullable|string|max:2000','location'=>'nullable|string|max:255','is_admin'=>'prohibited','suspended_at'=>'prohibited',
        ]);
        if($v['is_worker']??false) $r->validate(['skills'=>'required|string|min:2','bio'=>'required|string|min:5']);
        $u=User::create($v);
        Domain::notify($u->id,'welcome','Bienvenue sur TASK','Votre compte est prêt. Explorez les tâches et services.');
        return response()->json(['data'=>['token'=>$u->createToken('task-app')->plainTextToken,'user'=>Domain::user($u->id,true)]],201);
    }
    public function login(Request $r)
    {
        $v=$r->validate(['email'=>'required|email','password'=>'required|string']);
        $u=User::where('email',strtolower(trim($v['email'])))->first();
        if(!$u || !Hash::check($v['password'],$u->password)) throw ValidationException::withMessages(['email'=>['Identifiants incorrects.']]);
        abort_if($u->suspended_at,403,'Ce compte est suspendu.');
        return response()->json(['data'=>['token'=>$u->createToken('task-app')->plainTextToken,'user'=>Domain::user($u->id,true)]]);
    }
    public function me(Request $r) { return response()->json(['data'=>Domain::user($r->user()->id,true)]); }
    public function update(Request $r)
    {
        $v=$r->validate(['name'=>'sometimes|required|string|min:2|max:120','phone'=>'nullable|string|max:40','is_worker'=>'sometimes|boolean','skills'=>'nullable|string|max:2000','experience'=>'nullable|string|max:2000','bio'=>'nullable|string|max:3000','location'=>'nullable|string|max:255','avatar_url'=>'nullable|url:http,https|max:2048','portfolio_url'=>'nullable|url:http,https|max:2048','theme'=>'sometimes|in:light,dark','is_admin'=>'prohibited','suspended_at'=>'prohibited','email'=>'prohibited']);
        $u=$r->user();
        if(($v['is_worker']??$u->is_worker) && (empty($v['skills']??$u->skills)||empty($v['bio']??$u->bio))) throw ValidationException::withMessages(['skills'=>['Un profil travailleur nécessite des compétences et une description.']]);
        // Disabling worker mode cannot abandon an active assignment.
        if(isset($v['is_worker'])&&!$v['is_worker']) abort_if(DB::table('tasks')->where('worker_id',$u->id)->whereIn('status',['assigned','in_progress','disputed'])->exists(),409,'Terminez vos missions actives avant de désactiver le profil travailleur.');
        $u->fill($v)->save();
        return response()->json(['data'=>Domain::user($u->id,true)]);
    }
    public function avatar(Request $r)
    {
        $r->validate(['image'=>'required|file|mimes:jpg,jpeg,png,webp|max:2048']);
        $image=$r->file('image');
        abort_unless(@getimagesize($image->getRealPath()),422,'Le fichier doit être une image valide.');
        $path=$image->store('avatars','public');
        $r->user()->update(['avatar_url'=>$r->getSchemeAndHttpHost().'/api/avatars/'.basename($path)]);
        return response()->json(['data'=>Domain::user($r->user()->id,true)]);
    }
    public function avatarFile(string $filename)
    {
        abort_unless(preg_match('/^[A-Za-z0-9_-]+\.(jpg|jpeg|png|webp)$/i',$filename),404);
        $path=Storage::disk('public')->path('avatars/'.$filename);
        abort_unless(is_file($path),404);return response()->file($path,['X-Content-Type-Options'=>'nosniff']);
    }
    public function logout(Request $r)
    {
        $r->user()->currentAccessToken()?->delete();
        return response()->json(['data'=>['message'=>'Déconnexion effectuée.']]);
    }
    public function workers(Request $r)
    {
        $q=DB::table('users')->where('is_worker',true)->whereNull('suspended_at')->whereNotIn('id',Domain::blockedIds($r->user()->id));
        if($search=$r->query('search')) $q->where(fn($x)=>$x->where('name','like','%'.$search.'%')->orWhere('skills','like','%'.$search.'%')->orWhere('bio','like','%'.$search.'%'));
        if($location=$r->query('location')) $q->where('location','like','%'.$location.'%');
        return response()->json(['data'=>$q->limit(100)->get()->map(fn($u)=>Domain::user($u->id))->all()]);
    }
}
