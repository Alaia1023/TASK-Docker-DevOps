<?php
/** Prepare the local database without resetting existing data. */
$root = dirname(__DIR__);
$backend = $root . DIRECTORY_SEPARATOR . 'backend';
if (!is_file($backend . '/vendor/autoload.php')) {
    fwrite(STDERR, "Dependances absentes : executer composer install dans backend.\n");
    exit(1);
}
if (!is_file($backend . '/.env')) {
    copy($backend . '/.env.example', $backend . '/.env');
}
$envPath = $backend . '/.env';
$env = file_get_contents($envPath);
if (!preg_match('/^APP_KEY=base64:.+$/m', $env)) {
    $env = preg_replace('/^APP_KEY=.*$/m', 'APP_KEY=base64:' . base64_encode(random_bytes(32)), $env);
    file_put_contents($envPath, $env);
}
$database = $backend . '/database/database.sqlite';
$newDatabase = !is_file($database) || filesize($database) === 0;
if (!is_file($database)) {
    touch($database);
}
chdir($backend);
$command = escapeshellarg(PHP_BINARY) . ' artisan migrate --force --no-interaction';
passthru($command, $exit);
if ($exit !== 0) exit($exit);
if ($newDatabase) {
    passthru(escapeshellarg(PHP_BINARY) . ' artisan db:seed --force --no-interaction', $exit);
    if ($exit !== 0) exit($exit);
}
echo $newDatabase ? "Base de demonstration creee.\n" : "Base existante conservee.\n";
