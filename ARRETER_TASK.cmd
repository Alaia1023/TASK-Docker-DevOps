@echo off
setlocal
cd /d "%~dp0"

call scripts\find-php.cmd
if errorlevel 1 exit /b 1

set "TASK_ROOT=%~dp0"

powershell.exe -NoProfile -Command "$ErrorActionPreference='Stop'; $root=$env:TASK_ROOT; $php=(Resolve-Path -LiteralPath $env:TASK_PHP).Path; $pidFile=Join-Path $root 'runtime/server-pids.txt'; if(Test-Path -LiteralPath $pidFile){foreach($line in Get-Content -LiteralPath $pidFile){$serverId=0;if([int]::TryParse($line,[ref]$serverId)){$process=Get-CimInstance Win32_Process -Filter ('ProcessId='+$serverId) -ErrorAction SilentlyContinue;if($process -and $process.ExecutablePath -eq $php -and $process.CommandLine -match 'artisan.+serve|127\.0\.0\.1:3000'){taskkill.exe /PID $serverId /T /F | Out-Null}}}; Remove-Item -LiteralPath $pidFile}; Write-Output 'TASK servers have been stopped.'"
