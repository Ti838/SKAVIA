@echo off
setlocal
cd /d "%~dp0..\admin-web"

if not exist "node_modules\next\dist\bin\next" (
  echo SKAVIA web dependencies were not found in admin-web\node_modules.
  echo Open a terminal in this folder and run npm install first.
  pause
  exit /b 1
)

where node >nul 2>nul
if errorlevel 1 (
  echo Node.js was not found on PATH. Install Node.js 20+ and retry.
  pause
  exit /b 1
)

node "node_modules\next\dist\bin\next" dev -p 3001 --hostname 127.0.0.1
pause