<?php

use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Route;

Route::get('/', function () {
    return view('welcome');
});

Route::get('/healthz', function () {
    return response()->json([
        'status' => 'ok',
    ]);
});

Route::get('/readyz', function () {
    try {
        DB::connection()->select('SELECT 1');

        return response()->json([
            'status' => 'ready',
            'checks' => [
                'database' => 'ok',
            ],
        ]);
    } catch (\Throwable $exception) {
        report($exception);

        return response()->json([
            'status' => 'not_ready',
            'checks' => [
                'database' => 'failed',
            ],
        ], 503);
    }
});

Route::get('/version', function () {
    return response()->json([
        'application' => 'TASK',
        'version' => config('version.version'),
        'git_sha' => config('version.git_sha'),
    ]);
});
