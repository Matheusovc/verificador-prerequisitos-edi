@echo off
title Verificador de Pre-Requisitos @EDI
rem --- Auto-eleva para Administrador (checagens precisam de admin) ---
net session >nul 2>&1
if %errorlevel% neq 0 (
    echo Solicitando permissao de Administrador...
    powershell -NoProfile -Command "Start-Process -Verb RunAs -FilePath 'powershell' -ArgumentList '-NoProfile','-ExecutionPolicy','Bypass','-File','\"%~dp0Verificar-PreRequisitos.ps1\"'"
    exit /b
)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Verificar-PreRequisitos.ps1"
