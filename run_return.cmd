@echo off
setlocal
if not defined GODOT_BIN set "GODOT_BIN=%~dp0output\S0\runtime\godot.exe"
if not exist "%GODOT_BIN%" (
    echo Set GODOT_BIN to a Godot 4.7.2 executable.
    exit /b 1
)
"%GODOT_BIN%" --path "%~dp0." res://scenes/return/title.tscn
exit /b %errorlevel%
