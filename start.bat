@echo off
rem Double-click to run Natya Drishti on Windows.
rem The first run installs everything; later runs just start the app.
setlocal
title Natya Drishti
cd /d "%~dp0"

if not exist "bharatnatyam_backend\main.py" (
  echo Project files not found next to start.bat.
  echo If you opened this from inside a zip, right-click the zip, choose
  echo "Extract All", then run start.bat from the extracted folder.
  goto fail
)

rem ---- Check Python and Node.js ----
set "PY="
py -3 -c "import sys; sys.exit(sys.version_info < (3, 11))" >nul 2>nul && set "PY=py -3"
if not defined PY python -c "import sys; sys.exit(sys.version_info < (3, 11))" >nul 2>nul && set "PY=python"
if not defined PY (
  echo Python 3.11 or newer is needed. Install it from https://www.python.org/downloads/
  echo and tick "Add python.exe to PATH" in the installer. Then run this again.
  goto fail
)
where npm >nul 2>nul
if errorlevel 1 (
  echo Node.js is needed. Install the LTS version from https://nodejs.org/
  echo Then run this again.
  goto fail
)

rem ---- Make sure the ports are free ----
netstat -ano | findstr /r /c:":8000 .*LISTENING" /c:":5173 .*LISTENING" >nul
if not errorlevel 1 (
  echo Port 8000 or 5173 is already in use. The app may already be running:
  echo try http://localhost:5173 in your browser, or close its other window first.
  goto fail
)

rem ---- Install packages, only if missing or changed since last time ----
set "VPY=bharatnatyam_backend\venv\Scripts\python.exe"
"%VPY%" -c "" >nul 2>nul
if errorlevel 1 (
  echo Creating the Python environment...
  %PY% -m venv --clear bharatnatyam_backend\venv
  if errorlevel 1 goto fail
)
fc /b bharatnatyam_backend\requirements.txt bharatnatyam_backend\venv\installed.txt >nul 2>nul
if errorlevel 1 (
  echo Installing backend packages. The first time can take several minutes...
  echo It may look stuck near the end. Please leave this window open.
  "%VPY%" -m pip install --disable-pip-version-check -r bharatnatyam_backend\requirements.txt
  if errorlevel 1 goto fail
  copy /y bharatnatyam_backend\requirements.txt bharatnatyam_backend\venv\installed.txt >nul
)
fc /b frontend\package-lock.json frontend\node_modules\installed.json >nul 2>nul
if errorlevel 1 (
  echo Installing frontend packages...
  pushd frontend
  call npm ci --no-audit --no-fund
  if errorlevel 1 goto fail
  copy /y package-lock.json node_modules\installed.json >nul
  popd
)

rem ---- Start the backend in this same window and wait until it answers ----
echo.
echo Starting the pose server...
cd bharatnatyam_backend
start "" /b venv\Scripts\python.exe -m uvicorn main:app --host 127.0.0.1 --port 8000
cd ..
set /a TRIES=0

:wait
curl -s -o nul http://127.0.0.1:8000/docs
if not errorlevel 1 goto ready
set /a TRIES+=1
if %TRIES% geq 90 (
  echo The pose server did not start. The messages above should say why.
  goto fail
)
ping -n 2 127.0.0.1 >nul
goto wait

:ready
echo.
echo  Natya Drishti is opening at http://localhost:5173
echo  Keep this window open while you use it. Close it to stop the app.
echo.
rem Overrides frontend\.env so the site always uses the server started above.
set "VITE_API_URL=http://127.0.0.1:8000"
cd frontend
call npm run dev -- --port 5173 --strictPort --open
echo.
echo The app has stopped. Close this window.
pause
exit /b 0

:fail
echo.
pause
exit /b 1
