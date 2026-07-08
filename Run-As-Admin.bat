@echo off
chcp 65001 >nul
setlocal

set "SCRIPT=%~dp0PopupBlocker.ps1"

if not exist "%SCRIPT%" (
  echo Missing PopupBlocker.ps1
  pause
  exit /b 1
)

powershell -NoProfile -ExecutionPolicy Bypass -Command "Start-Process -FilePath PowerShell -Verb RunAs -ArgumentList @('-NoProfile','-ExecutionPolicy','Bypass','-NoExit','-File','%SCRIPT%')"

