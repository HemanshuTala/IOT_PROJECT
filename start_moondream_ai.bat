@echo off
title ThirdEye Moondream VLM AI Server (Port 8000)
cd /d "%~dp0moondream_backend"
echo ========================================================
echo  Starting Moondream AI FastAPI Server on Port 8000
echo  Obstacle Detection + Spoken Navigation Guidance
echo ========================================================
python app.py
pause
