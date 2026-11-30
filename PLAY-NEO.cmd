@echo off
rem VIctory-Neo (KyleS98/VIctory-Neo at 2b5601a, built from source in BOOM's
rem neo branch), started the way its README measures it, for a side-by-side
rem test with BOOM's perf-4070s build on the same PC.
rem Put this file and this build's victory.exe in a folder of their own (not
rem over BOOM's victory.exe), and set GAME below to your game folder.
rem Nothing is written into the game folder. Neo keeps its caches, logs and
rem settings under %LOCALAPPDATA%\victory-neo (VICTORY_HOME), apart from
rem BOOM's %LOCALAPPDATA%\victory, so neither drops the other's caches. The
rem first start translates every shader again for this build.
rem   PLAY-NEO.cmd        Series S profile, DLSS Performance, 30 fps cap
rem   PLAY-NEO.cmd quality  the same with DLSS Quality (Neo's default)
rem   PLAY-NEO.cmd smooth   no cap, even frames (Neo's --smooth)
setlocal
set "VICTORY_HOME=%LOCALAPPDATA%\victory-neo"
set "GAME=%~dp0"
if exist "%~dp0game-folder.txt" set /p GAME=<"%~dp0game-folder.txt"
if not exist "%GAME%\game_scarlett_master.exe" (
  echo game_scarlett_master.exe not found in "%GAME%".
  echo Put this folder's path to the game in game-folder.txt next to this file,
  echo for example:  D:\GTA6.Xbox.v1.0.2.1-CYBERLEEK
  pause
  exit /b 1
)
set "DLSS=performance"
set "CAP=--fps 30"
if /i "%~1"=="quality" set "DLSS=quality"
if /i "%~1"=="smooth" set "CAP=--smooth"
rem Neo's play has the card's clock loop off, write faults without the lock
rem and stores beside the guard by its own defaults; nothing is added here.
"%~dp0victory.exe" play "%GAME%\game_scarlett_master.exe" --series-s --dlss %DLSS% %CAP%
echo.
echo Logs: %LOCALAPPDATA%\victory-neo\logs
pause
