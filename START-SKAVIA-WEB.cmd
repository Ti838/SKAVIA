@echo off
setlocal
cd /d "%~dp0admin-web"

if not exist "node_modules\next\dist\bin\next" (
  echo SKAVIA web dependencies were not found in admin-web\node_modules.
  echo Open a terminal in this folder and run npm install first.
  pause
  exit /b 1
)

"D:\NodeJS\node.exe" "node_modules\next\dist\bin\next" dev -p 3001 --hostname 127.0.0.1
pause
