@echo off
echo Building Puruva Jungle Mystery PCK with Godot 4.3...
set GODOT_BIN=godot
if exist "%~dp0Godot_v4.3-stable_win64_console.exe" set GODOT_BIN="%~dp0Godot_v4.3-stable_win64_console.exe"
if exist "%~dp0Godot_v4.3-stable_win64.exe" if not exist "%~dp0Godot_v4.3-stable_win64_console.exe" set GODOT_BIN="%~dp0Godot_v4.3-stable_win64.exe"

%GODOT_BIN% --headless --path "%~dp0" --export-pack "Jungle Mystery PCK" "%~dp0JungleMystery.pck"
if exist "%~dp0JungleMystery.pck" (
    echo SUCCESS: JungleMystery.pck created for Godot 4.3.
    echo Copying to Android assets...
    copy /Y "%~dp0JungleMystery.pck" "%~dp0..\..\flutter_puruva_kids\android\app\src\main\assets\main.pck"
    copy /Y "%~dp0JungleMystery.pck" "%~dp0..\..\flutter_puruva_kids\android\app\src\main\assets\JungleMystery.pck"
    echo Copied successfully to Android assets!
) else (
    echo PCK build failed.
)
pause

