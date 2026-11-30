@echo off
rem BOOM "combo": KyleS98/VIctory-Neo (2b5601a) with what BOOM measured on an
rem RTX 4070 SUPER / i7-12700KF / 32 GB, built from source in BOOM's combo
rem branch. Neo brings the threads kept out of each other's way, faults
rem without the lock, stores beside the guard and the card's clock loop off
rem (its own defaults). On top, from BOOM's runs:
rem   VICTORY_FRONT_FEW=64        "nothing new" polls on the kept threads (new
rem                               switch, ported): refreshes 11.3 -> 9.0 ms
rem   VICTORY_COPY_BESIDE=1       the game's memcpy/memset into watched memory
rem                               beside the guards, with Neo's store beside
rem   VICTORY_ASK_FIRST=1         the write watch asked beside the planning
rem                               (4.5 -> 3.7 ms on the VIctory-NVIDIA base)
rem   VICTORY_LAND_BEFORE_REMAP=0 no wait for the card before the game remaps
rem                               memory (5.9 ms a frame of the game's threads
rem                               on the VIctory-NVIDIA base here)
rem   VICTORY_CARD_BUFFERS_MB=1536, VICTORY_CARD_BUFFERS_MIN_KB=64,
rem   VICTORY_WINDOWS_BAR_MB=1024 more of the game's buffers on the card
rem                               (11-14 -> 17-19 fps on the perf-4070s line)
rem and fat LTO in the build. Guesses, from Neo's own measurements on its PC
rem (docs/speed-methods.md), not yet run on a 12700KF:
rem   VICTORY_THIN_THREADS=4      four threads translating the game's lists,
rem                               not eight: 39.4 against 38.4 fps there, the
rem                               preparing thread 22.8 ms a frame against
rem                               24.4, fewer threads beside the game's own
rem   VICTORY_LAZY_COMPARE_MB=64, VICTORY_LAZY_NARROW=1  big card copies
rem                               compared only where written lately: 40.0-
rem                               40.1 against 39.0-39.4 there, the picture
rem                               the same cell by cell
rem   VICTORY_HELPER_PRIORITY=1   the threads a frame waits for, and their
rem                               helpers, above normal priority: a timeline
rem                               had them woken and not running for 4-11 ms
rem                               of a frame while the game's own workers held
rem                               every processor (cores.rs); BOOM's own
rem                               launcher ran with it
rem   (ecores) VICTORY_THREAD_CPUS=victory-list=16-19;victory-pipelines=16-19
rem                               the threads that translate the game's lists
rem                               and make pipelines on the 12700KF's four
rem                               E-cores (logical processors 16-19), so that
rem                               none runs beside the game's own threads on
rem                               the P-cores (the game keeps its threads to
rem                               the first sixteen). Neo's largest single
rem                               gain was this kind of split on its Ryzen:
rem                               34.8 -> 39.4 fps. Here the four E-cores may
rem                               be too slow for the lists: try it, compare.
rem Put this file and this build's victory.exe in a folder of their own, with
rem a game-folder.txt holding the path of your game folder.
rem Nothing is written into the game folder; caches, logs and settings go to
rem %LOCALAPPDATA%\victory-combo, apart from BOOM's and Neo's.
rem   PLAY-COMBO.cmd          all of the above, Series S, DLSS Performance, 30 cap
rem   PLAY-COMBO.cmd neo      Neo as it is (no BOOM switches), the same profile
rem   PLAY-COMBO.cmd safe     the above without LAND_BEFORE_REMAP=0 (use it if a
rem                           patch of the picture flickers wrong)
rem   PLAY-COMBO.cmd ecores   the above, with lists and pipelines on the E-cores
setlocal
set "VICTORY_HOME=%LOCALAPPDATA%\victory-combo"
set "GAME=%~dp0"
if exist "%~dp0game-folder.txt" set /p GAME=<"%~dp0game-folder.txt"
if not exist "%GAME%\game_scarlett_master.exe" (
  echo game_scarlett_master.exe not found in "%GAME%".
  echo Put the path of your game folder in game-folder.txt next to this file,
  echo for example:  D:\GTA6.Xbox.v1.0.2.1-CYBERLEEK
  pause
  exit /b 1
)
set "BOOM=--set VICTORY_FRONT_FEW=64 --set VICTORY_COPY_BESIDE=1 --set VICTORY_ASK_FIRST=1"
set "BOOM=%BOOM% --set VICTORY_CARD_BUFFERS_MB=1536 --set VICTORY_CARD_BUFFERS_MIN_KB=64 --set VICTORY_WINDOWS_BAR_MB=1024"
set "BOOM=%BOOM% --set VICTORY_THIN_THREADS=4 --set VICTORY_LAZY_COMPARE_MB=64 --set VICTORY_LAZY_NARROW=1"
set "BOOM=%BOOM% --set VICTORY_HELPER_PRIORITY=1"
set "REMAP=--set VICTORY_LAND_BEFORE_REMAP=0"
set "CORES="
if /i "%~1"=="ecores" set "CORES=--set VICTORY_THREAD_CPUS=victory-list=16-19;victory-pipelines=16-19"
if /i "%~1"=="neo" (set "BOOM=" & set "REMAP=")
if /i "%~1"=="safe" set "REMAP="
echo Starting: Series S, DLSS Performance, 30 fps cap %~1
"%~dp0victory.exe" play "%GAME%\game_scarlett_master.exe" --series-s --dlss performance --fps 30 %BOOM% %REMAP% %CORES%
echo.
echo Logs: %VICTORY_HOME%\logs
pause
