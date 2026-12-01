@echo off
rem Prototipo da HUD da lua. Usa um APPDATA separado: o seu save do Survival nao e tocado.
setlocal
set "EXODUS_PROTO_SANDBOX=1"
set "APPDATA=%TEMP%\exodus_moon_hud_proto"
if not exist "%APPDATA%" mkdir "%APPDATA%"
cd /d "%~dp0..\.."
"Godot_v4.7.2-stable_win64.exe" --path . --resolution 816x624 --script res://prototypes/moon-hud/moon_hud_proto.gd %*
