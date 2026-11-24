@echo off
title ThirdEye Express Backend (Port 5000)
cd /d "%~dp0backend_express"
echo ========================================================
echo  Starting ThirdEye Node.js Express Backend on Port 5000
echo  MongoDB Atlas + Socket.io + Twilio Cloud Dispatch
echo ========================================================
node server.js
pause
