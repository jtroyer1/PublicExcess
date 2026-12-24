@echo off
rem Starts Overkill O'Clock. Uses the bundled Godot if it is there, otherwise "godot" from the PATH.
cd /d "%~dp0"
set "GODOT=tools\godot\Godot_v4.8-stable_win64.exe"
if not exist "%GODOT%" set "GODOT=godot"
if not exist ".godot\imported" "%GODOT%" --headless --path . --import
start "" "%GODOT%" --path . -- %*
