@echo off
setlocal
pushd "%~dp0..\.."
set "APPDATA=%CD%\captures\gilded_midas_characters\profile"
if not exist "%APPDATA%" mkdir "%APPDATA%"
"%CD%\Godot_v4.7.2-stable_win64_console.exe" --path "%CD%" --fixed-fps 60 -s res://prototypes/midas-curse/preview.gd -- %*
set "MIDAS_EXIT=%ERRORLEVEL%"
popd
exit /b %MIDAS_EXIT%
