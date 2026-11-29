
@echo off
setlocal
cd /d "%~dp0"

call scripts\find-php.cmd
if errorlevel 1 goto error

"%TASK_PHP%" scripts\setup.php
if errorlevel 1 goto error

if not exist "web\index.html" (
  echo Web build is missing. Build Flutter, then copy mobile\build\web to web.
  goto error
)

set "TASK_ROOT=%~dp0"
if not exist "runtime" mkdir runtime

powershell.exe -NoProfile -Command "$ErrorActionPreference='Stop'; $root=$env:TASK_ROOT; $php=(Resolve-Path -LiteralPath $env:TASK_PHP).Path; foreach($port in 8000,3000){$listener=Get-NetTCPConnection -State Listen -LocalPort $port -ErrorAction SilentlyContinue; if($listener){throw ('Port '+$port+' is already in use. Stop the existing server before restarting.')}}; $api=Start-Process -FilePath $php -ArgumentList @('artisan','serve','--host=127.0.0.1','--port=8000','--no-reload') -WorkingDirectory (Join-Path $root 'backend') -RedirectStandardOutput (Join-Path $root 'runtime/api-out.log') -RedirectStandardError (Join-Path $root 'runtime/api-error.log') -WindowStyle Hidden -PassThru; $web=Start-Process -FilePath $php -ArgumentList @('-S','127.0.0.1:3000','-t','web') -WorkingDirectory $root -RedirectStandardOutput (Join-Path $root 'runtime/web-out.log') -RedirectStandardError (Join-Path $root 'runtime/web-error.log') -WindowStyle Hidden -PassThru; @($api.Id,$web.Id) | Set-Content -LiteralPath (Join-Path $root 'runtime/server-pids.txt'); $ready=$false; for($i=0;$i -lt 30;$i++){try{$response=Invoke-WebRequest -UseBasicParsing -Uri 'http://127.0.0.1:8000/up' -TimeoutSec 1; if($response.StatusCode -eq 200){$ready=$true;break}}catch{}; Start-Sleep -Milliseconds 400}; if(-not $ready){throw 'API is not ready. Check runtime/api-error.log, then run ARRETER_TASK.cmd.'}; Start-Process 'http://127.0.0.1:3000'"

if errorlevel 1 goto error

echo TASK is running at http://127.0.0.1:3000
echo Run ARRETER_TASK.cmd to stop both servers.
exit /b 0

:error
echo An error occurred while starting TASK. Read the message above and check the README.
pause
exit /b 1
