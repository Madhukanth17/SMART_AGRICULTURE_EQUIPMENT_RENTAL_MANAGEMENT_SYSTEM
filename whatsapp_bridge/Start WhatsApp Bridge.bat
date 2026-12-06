@echo off
title AgriRental WhatsApp Bridge (Port 3005)
cd /d "%~dp0"
if not exist node_modules (
  echo Installing dependencies...
  call npm install --no-audit --no-fund
)
start "" http://localhost:3005
node server.js
pause
