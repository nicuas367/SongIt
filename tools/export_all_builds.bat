@echo off
powershell -ExecutionPolicy Bypass -File "%~dp0export_all_builds.ps1" %*
