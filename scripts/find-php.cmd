@echo off
if defined TASK_PHP if exist "%TASK_PHP%" goto found
set "TASK_PHP=%~dp0..\tools\php\php.exe"
if exist "%TASK_PHP%" goto found
set "TASK_PHP=%~dp0..\.tools\php\php.exe"
if exist "%TASK_PHP%" goto found
for /f "delims=" %%P in ('where php.exe 2^>nul') do set "TASK_PHP=%%P"
if exist "%TASK_PHP%" goto found
echo PHP introuvable. Installer PHP ou definir TASK_PHP vers php.exe.
exit /b 1
:found
for %%P in ("%TASK_PHP%") do set "TASK_PHP_EXT=%%~dpPext"
exit /b 0
