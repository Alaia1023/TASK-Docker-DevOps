<?php
return [
    'paths'=>['api/*','sanctum/csrf-cookie'],
    'allowed_methods'=>['*'],
    'allowed_origins'=>array_filter(explode(',',env('FRONTEND_ORIGINS','http://localhost:3000,http://127.0.0.1:3000,http://localhost:8080,http://127.0.0.1:8080'))),
    'allowed_origins_patterns'=>[], 'allowed_headers'=>['*'], 'exposed_headers'=>[],
    'max_age'=>600,'supports_credentials'=>false,
];
