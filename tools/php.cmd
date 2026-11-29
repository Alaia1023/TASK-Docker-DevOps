@echo off
setlocal
call "%~dp0..\scripts\find-php.cmd"
if errorlevel 1 exit /b 1
"%TASK_PHP%" %*
exit /b %errorlevel%
