<?php
namespace App\Http\Middleware;
use Closure;
use Illuminate\Http\Request;
class EnsureActiveAccount
{
    public function handle(Request $request, Closure $next)
    {
        if ($request->user()?->suspended_at) {
            $request->user()->tokens()->delete();
            abort(403, 'Ce compte est suspendu.');
        }
        return $next($request);
    }
}
