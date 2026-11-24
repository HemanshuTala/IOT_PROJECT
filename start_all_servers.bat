@echo off
title ThirdEye System Orchestrator
echo ========================================================
echo  Launching ThirdEye Assistive Goggles & Guardian System
echo ========================================================
start "ThirdEye Express Backend (Port 5000)" cmd /k "cd /d %~dp0backend_express && node server.js"
start "ThirdEye Moondream AI (Port 8000)" cmd /k "cd /d %~dp0moondream_backend && python app.py"
echo.
echo [OK] Both Express Backend (5000) and Moondream AI (8000) launched!
echo.
echo To launch the Flutter Mobile App on your phone/emulator:
echo   flutter run
echo   - OR -
echo   cd smart_vision_goggles && flutter run
echo.
pause
