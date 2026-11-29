@echo off
rem BOOM (vnv-merge) launcher: VIctory-NVIDIA v2026.11.29.01 with this
rem repository's changes, tuned for an RTX 4070 SUPER (12 GB) with an Intel
rem i7-12700KF and 32 GB. Pick resolution, DLSS, frame generation, ray
rem tracing, shader pre-compiling and more.
rem Put this file and victory.exe next to your own game_scarlett_master.exe. ASCII only.
rem   PLAY.cmd           menu (Enter on the first screen starts with your last choices)
rem   PLAY.cmd last      start with your last choices, no questions
rem   PLAY.cmd preload   pre-compile every shader and pipeline now, then start
rem   PLAY.cmd diag      your last choices with victory-diag.exe (measuring)
rem   PLAY.cmd diag-plain  the same, title memory copied without the page
rem                      guard: for timing only, it can crash
setlocal EnableDelayedExpansion
set "VX=%~dp0victory.exe"
set "HOME_V=%LOCALAPPDATA%\victory"
rem victory.exe keeps everything in VICTORY_HOME when it is set; so does this file.
if defined VICTORY_HOME set "HOME_V=%VICTORY_HOME%"
set "LAST=%HOME_V%\launcher-last.cmd"
set "PROFILE=vnv-1"
if not exist "%VX%" (
  echo victory.exe not found next to this file: %VX%
  pause & exit /b 1
)
if not exist "%~dp0game_scarlett_master.exe" (
  echo game_scarlett_master.exe not found next to this file.
  echo Put PLAY.cmd and victory.exe into the folder of your own dump of the game.
  pause & exit /b 1
)
if not exist "%HOME_V%" mkdir "%HOME_V%" >nul 2>nul

rem ---- Windows 10: Microsoft's D3D12 Agility SDK ----
rem Windows 10's own D3D12 stops at shader model 6.5 and the game needs 6.6.
rem victory-win10.exe loads Microsoft's newer runtime from the D3D12 folder.
set "HERE=%~dp0"
set "WINBUILD=0"
for /f "tokens=2 delims=[]" %%V in ('ver') do for /f "tokens=4 delims=. " %%B in ("%%V") do set "WINBUILD=%%B"
if %WINBUILD% GTR 0 if %WINBUILD% LSS 22000 call :win10

rem ---- defaults: the RTX 4070 SUPER profile ----
call :defaults
set "C_TUNED="
if exist "%LAST%" call "%LAST%"
rem Saved choices from before this profile: the speed choices move to the
rem profile's once, the picture choices (size, window) stay.
set "NOTE="
if not "!C_TUNED!"=="%PROFILE%" (
  call :tuned
  call :remember
  set "NOTE=Speed settings were set to the RTX 4070 SUPER profile (once)."
)

set "FORCE_PRELOAD=0"
set "DIAGSET="
set "DIAGRUN="
if /i "%~1"=="preload" set "FORCE_PRELOAD=1" & goto :go
if /i "%~1"=="diag-plain" set "DIAGSET=--set VICTORY_COPY_MODE=plain"
if /i "%~1"=="diag" set "DIAGRUN=1"
if /i "%~1"=="diag-plain" set "DIAGRUN=1"
if not defined DIAGRUN goto :nodiag
rem The diagnostics build, measuring only: its own pre-compile key would flip
rem the normal one, so no pre-compile (the shaders are translated already).
rem VICTORY_COPY_MODE goes on the command line only, never into the
rem settings file, so the next normal start does not have it.
if not exist "%~dp0victory-diag.exe" (
  echo victory-diag.exe not found next to this file.
  pause
  exit /b 1
)
set "VX=%~dp0victory-diag.exe"
set "C_PRELOAD=off"
echo Diagnostics build !DIAGSET!
goto :go
:nodiag
if /i "%~1"=="last" goto :go

:menu
cls
echo ============================================================
echo   BOOM on VIctory-NVIDIA 2026.11.29     RTX 4070 SUPER profile
echo ============================================================
call :show
if defined NOTE (
  echo.
  echo   !NOTE!
)
echo.
echo   Enter  start with these
echo   C      change them
echo   P      pre-compile all shaders and pipelines now, then start
echo   R      back to the RTX 4070 SUPER settings
echo.
set "A="
set /p A=Choice [Enter]:
if /i "%A%"=="P" set "FORCE_PRELOAD=1" & goto :go
if /i "%A%"=="R" (
  call :defaults
  call :remember
  set "NOTE=Back to the RTX 4070 SUPER settings."
  goto :menu
)
if /i not "%A%"=="C" goto :go

rem ---- 1. resolution ----
cls
echo 1/9  Resolution (output; Series S is always 1920x1080)
echo   1. 2560x1440                                  (recommended)
echo   2. 1920x1080 rendered, upscaled to 2560x1440
echo   3. 3840x2160  (4K; too heavy for a 12 GB card)
set "A="
set /p A=Choice [1]:
set "C_RES=1440"
if "%A%"=="2" set "C_RES=1080to1440"
if "%A%"=="3" set "C_RES=4k"

rem ---- 2. window ----
cls
echo 2/9  Window
echo   1. Fullscreen, no border   (recommended; fills the whole screen)
echo   2. In a window
set "A="
set /p A=Choice [1]:
set "C_WIN=full"
if "%A%"=="2" set "C_WIN=window"

rem ---- 3. console profile ----
cls
echo 3/9  Console profile
echo   1. Series X   (default: the full-detail profile)
echo   2. Series S   (1920x1080 picture; the scene follows the DLSS mode, much softer)
set "A="
set /p A=Choice [1]:
set "C_CONSOLE=x"
if "%A%"=="2" set "C_CONSOLE=s"

rem ---- 4. DLSS ----
rem Balanced on the 12 GB card: in towns the CPU sets the frame rate either
rem way, but on open water the card does (about 21 fps at Quality on a 4070
rem SUPER), and frame generation needs some of the card's time and memory too.
cls
echo 4/9  DLSS upscaling   (the scene's size: Series X at 2560x1440 / Series S at 1920x1080)
echo   1. Quality             (1707x960 / 1280x720)
echo   2. Balanced            (1485x835 / 1113x626)   recommended for the RTX 4070 SUPER
echo   3. Performance         (1280x720 / 960x540)
echo   4. DLAA                (native: 2560x1440 / 1920x1080, slowest)
echo   5. Off                 (the game's own upscaling; no frame generation then)
echo   6. Ultra Performance   (853x480 / 640x360, softest)
set "A="
set /p A=Choice [2]:
set "C_DLSS=balanced"
if "%A%"=="1" set "C_DLSS=quality"
if "%A%"=="3" set "C_DLSS=performance"
if "%A%"=="4" set "C_DLSS=dlaa"
if "%A%"=="5" set "C_DLSS=off"
if "%A%"=="6" set "C_DLSS=ultraperformance"

rem ---- 5. frame generation ----
rem Not loaded by default in this profile: the frames counted are the ones
rem rendered, and frame generation made ready holds back 14 percent of the
rem card's texture memory (VICTORY_TEXTURE_ROOM_PERCENT=86, play.rs) and loads
rem Streamline's frame generation; on a 12 GB card the textures get it all.
rem Wanted anyway, on from the start is better than switched on later in F1:
rem on from the start the layer keeps a fifth of the card's memory free for it
rem (80 percent texture room); switched on later on a full 12 GB card it can
rem run past the budget and unevenly (README, "Frame generation needs room").
cls
echo 5/9  DLSS frame generation   (needs DLSS on; the RTX 4070 SUPER does 2x, 3x-4x with MFG Unlocker)
echo   1. Not loaded   (recommended: real frames only, and all of the card's memory for textures)
echo   2. Ready, off   (F1 can switch it on; a seventh of the texture memory is held back for it)
echo   3. 2x, on from the start   (about twice the frames shown, a little more input lag)
echo   4. 3x   (RTX 50, or RTX 40 with MFG Unlocker)
echo   5. 4x   (RTX 50, or RTX 40 with MFG Unlocker)
set "A="
set /p A=Choice [1]:
set "C_FG=none"
if "%A%"=="2" set "C_FG=ready"
if "%A%"=="3" set "C_FG=2"
if "%A%"=="4" set "C_FG=3"
if "%A%"=="5" set "C_FG=4"

rem ---- 5b. MFG Unlocker ----
rem dashdogy/MFG-Unlocker (MIT), someone else's mod: on an RTX 40 it lets
rem DLSS frame generation make more than one frame per rendered frame; the
rem layer gives no more than Streamline then reports (streamline.rs, present).
rem victory.exe loads it at the start (VICTORY_MFG_UNLOCKER=1, play.rs).
set "C_MFG=0"
if "%C_FG%"=="none" goto :mfg_done
set "D_MFG=1"
if "%C_FG%"=="3" set "D_MFG=2"
if "%C_FG%"=="4" set "D_MFG=2"
cls
echo 5/9  MFG Unlocker   (a mod, not ours: github.com/dashdogy/MFG-Unlocker)
echo   Lets the RTX 4070 SUPER's frame generation go past 2x (3x, 4x). NVIDIA does
echo   not support it; if the game fails, turn it off here. Backspace opens its menu.
echo   On a 12 GB card 3x and more need memory: choose frame generation on from the start.
echo   1. Off
echo   2. On   (MFGUnlocker.dll from this folder if it is there, else downloaded once)
set "A="
set /p A=Choice [!D_MFG!]:
if "%A%"=="" set "A=!D_MFG!"
if "%A%"=="2" set "C_MFG=1"
:mfg_done

rem ---- 6. frame rate cap ----
rem 30 is the title's own frame interval: frames then start every 33.3 ms, so
rem time the layer has to spare in a light frame is not spent racing ahead and
rem the frame times stay even.
cls
echo 6/9  Frame rate cap   (frames rendered; frame generation shows twice as many)
echo   1. 30   (recommended: the game's own rate, the steadiest)
echo   2. None
echo   3. 60
echo   4. 120
echo   5. 144
echo   6. other
set "A="
set /p A=Choice [1]:
set "C_FPS=30"
if "%A%"=="2" set "C_FPS=1000"
if "%A%"=="3" set "C_FPS=60"
if "%A%"=="4" set "C_FPS=120"
if "%A%"=="5" set "C_FPS=144"
if "%A%"=="6" set /p C_FPS=Frames a second, 1 to 1000:

rem ---- 7. ray tracing ----
rem The title's own ray tracing (VICTORY_BVH_BUILDER=1, F1's RAY TRACING):
rem the release measured 25+ fps with it in play on an RTX 5070 12 GB
rem (Series X, DLSS), 9-14 before. Here the CPU side sets the rate already
rem without it, so expect less than that.
cls
echo 7/9  Ray tracing   (the game's own: reflections, shadows and light from rays)
echo   1. Off   (recommended for the steadiest frame rate)
echo   2. On    (25+ fps on an RTX 5070 in the release's own runs; a mild flicker on
echo             foliage while shaders still compile)
set "A="
set /p A=Choice [1]:
set "C_RT=0"
if "%A%"=="2" set "C_RT=1"

rem ---- 8. speed ----
cls
echo 8/9  Speed settings
echo   1. Fast: the release's own settings, plus six list threads, more of the
echo      title's memory on the card, fills served on the card, write faults
echo      without the lock, and less waiting on the submitting thread   (recommended)
echo   2. Plain: the release's own settings only   (try this if the picture breaks)
set "A="
set /p A=Choice [1]:
set "C_FAST=1"
if "%A%"=="2" set "C_FAST=0"

rem ---- 9. shader pre-compiling ----
rem The first start of each new victory.exe makes every shader before the
rem game by itself (play.rs). These are the launcher's own extra passes,
rem which also build the pipelines recorded since.
cls
echo 9/9  Extra shader pre-compiling before the game starts
echo   The first start of each new version compiles every shader by itself.
echo   1. Only when asked   (recommended: P on the first screen)
echo   2. Automatic   (also when the NVIDIA driver or these settings changed, or the
echo                   game recorded many new pipelines)
echo   3. Every start (slow to start)
set "A="
set /p A=Choice [1]:
set "C_PRELOAD=off"
if "%A%"=="2" set "C_PRELOAD=auto"
if "%A%"=="3" set "C_PRELOAD=always"

call :remember

:go
rem ---- the switches of the fast setting, name=value ----
rem The release's own tuned settings are play's defaults (play.rs, SETTINGS:
rem relay, card steps, the texture pass budget, helper priority, allocator
rem trim and more). These are this repository's, on top of them.
rem Title buffer copies in the card's memory up to 1.5 GB, not the 512 MB a
rem card of 12 GB or less gets by default (shadow.rs): in the PC's memory every
rem load, store and atomic a shader makes on them crosses the bus. On the RTX
rem 4070 SUPER (perf-4070s, diagnostics build, Series S, same place, 29 Nov):
rem 1 GB with BAR windows 17-19 fps, 512 MB without them 11-14 fps.
set "FASTSET="VICTORY_CARD_BUFFERS_MB=1536""
rem Windows (title memory outside buffers) in card memory the CPU maps, up to
rem 1 GB: needs Resizable BAR on in the BIOS; without it nothing changes.
set "FASTSET=!FASTSET! "VICTORY_WINDOWS_BAR_MB=1024""
rem Six threads translate the title's command lists, not eight (list/thin.rs):
rem VictoryUnified 2.0.0 measured 6 / 8 / 12 / 16 at 50.2 / 60.2 / 63.1 / 71.5
rem ms a frame; on the 12700KF they took 204-212 ms of CPU a frame at eight.
set "FASTSET=!FASTSET! "VICTORY_THIN_THREADS=6""
rem A fill behind a copy at its place in a list, reading only what the copy
rem writes, done on the card from the bytes the copy reads
rem (VICTORY_PLACED_READS, host/card_steps.rs), not refused until the flights
rem land: on an RTX 4070 SUPER, the opening's boat cutscene, those refusals
rem cost 9-14 ms of every frame of the submitting thread (runs v2q and cloud4,
rem 27 Nov: 37.9 ms a frame where the title asks for 33.3). Off by default.
set "FASTSET=!FASTSET! "VICTORY_PLACED_READS=1""
rem The fuller form (VICTORY_PLACED_FILLS, F1's CONSTANTS AFTER PLACED
rem COPIES): the fill's own constant view points at the copy's destination on
rem the card; on an RTX 3060 12 GB (Series X, 1440p) waits for flights 72 ->
rem 0.1 ms, the median frame 192.6 -> 100.8 ms. Off by default.
set "FASTSET=!FASTSET! "VICTORY_PLACED_FILLS=1""
rem A write fault on a guarded block opens it without the guards' lock
rem (VICTORY_FAULT_UNLOCKED, watch.rs; off by default, new on 26 Nov): in the
rem player's profile (RTX 4070 SUPER, 12700KF, 29 Nov) some 8,000 samples of
rem all threads waited for that lock, 5,254 of them the title's own threads in
rem the fault handler, and the submitting thread 8.6 % of its time.
set "FASTSET=!FASTSET! "VICTORY_FAULT_UNLOCKED=1""
rem A submission's one asking of the write watch begun on a thread of its
rem own as soon as the submission has the lock, beside the planning of the
rem steps done on the card (VICTORY_ASK_FIRST, watch.rs; off by default): the
rem asking is 4.3-5.4 ms a frame on the thread a frame waits for, the planning
rem ahead of it 5.8-18.5 ms (session 2026-11-28 00:45). watch.rs says why
rem nothing written is missed.
set "FASTSET=!FASTSET! "VICTORY_ASK_FIRST=1""
rem The submitting thread waits awake, 200 microseconds at most, for the last
rem of the work it spread over helpers before it sleeps (VICTORY_WAIT_SPIN,
rem shadow.rs; 0 by default): woken, a thread is not running for 50 us and
rem more, 95 times a frame, 2 to 4 ms a frame on the frame's chain (timeline
rem of 2026-11-27). Timing only; the helpers themselves still sleep.
set "FASTSET=!FASTSET! "VICTORY_WAIT_SPIN=200""

rem ---- this start's switches, name=value (beside the fast ones) ----
if "%C_WIN%"=="full" (set "MINE="VICTORY_FULLSCREEN=1"") else (set "MINE="VICTORY_FULLSCREEN=0"")
if "%C_RT%"=="1" set "MINE=!MINE! "VICTORY_BVH_BUILDER=1""
if "%C_MFG%"=="1" if not "%C_FG%"=="none" set "MINE=!MINE! "VICTORY_MFG_UNLOCKER=1""
if "%C_FAST%"=="1" set "MINE=!MINE! !FASTSET!"

rem ---- build the command ----
set "ARGS=--res %C_RES% --dlss %C_DLSS% --fps %C_FPS%"
if "%C_CONSOLE%"=="s" set "ARGS=!ARGS! --series-s"
if "%C_FG%"=="none" set "ARGS=!ARGS! --no-framegen-ready"
if not "%C_FG%"=="ready" if not "%C_FG%"=="none" set "ARGS=!ARGS! --framegen %C_FG%"
for %%S in (!MINE!) do set "ARGS=!ARGS! --set %%~S"

rem ---- the settings file every start reads ----
rem victory.exe applies victory-settings.txt at every start, also when it starts
rem the game again by itself (the first start of a new victory.exe restarts
rem once, 30 s in, and the F1 menu's SAVE AND RESTART). Those restarts carry
rem none of this file's --set switches or choices: the launcher used to drop
rem its choices from the settings file, so the run after the restart had stock
rem settings (Quality, no fast switches). The choices go
rem into the file now, so every start of the game has them. Every other F1
rem choice in the file is kept.
call :write_settings

rem ---- MFG Unlocker's DLL from this folder ----
if "%C_MFG%"=="1" if not "%C_FG%"=="none" call :stage_mfg

rem ---- shader pre-compiling ----
call :want_preload
set "PRE="
if "!DO_PRELOAD!"=="1" set "PRE=--preload"

rem ---- the power plan ----
rem The layer wakes its helper threads at every submission, many times a
rem frame; a plan that parks cores wakes them late. Only said, not changed.
set "PLAN="
for /f "tokens=2 delims=:" %%P in ('powercfg /getactivescheme 2^>nul') do set "PLAN=%%P"
rem (High performance 8c5e7fda-..., Ultimate performance e9a42b02-...)
set "PLANNOTE="
if defined PLAN if "!PLAN:8c5e7fda=!"=="!PLAN!" if "!PLAN:e9a42b02=!"=="!PLAN!" set "PLANNOTE=1"

rem ---- checks for frame generation ----
if not "%C_FG%"=="none" if not "%C_DLSS%"=="off" call :check_fg

echo.
call :show
echo.
if "!DO_PRELOAD!"=="1" (
  echo Pre-compiling shaders first: !WHY!
  echo The first time this can take a long while ^(the CPU does it: all 20 threads of
  echo the i7-12700KF are used^). Closing this window stops it; what is done is kept,
  echo and the next start goes on from there.
  echo.
)
if defined PLANNOTE (
  echo NOTE: Windows' power plan is not High or Ultimate performance. For the steadiest
  echo       frames: Control Panel, Power Options, High performance ^(while you play^).
  echo.
)
echo Starting...  F1 settings menu, F3 stats.
rem a crash leaves crash-<run>.log and crash-<run>.dmp next to this file
set "BEFORE="
for /f "delims=" %%F in ('dir /b /o-d "%~dp0crash-*.log" 2^>nul') do if not defined BEFORE set "BEFORE=%%F"
"%VX%" play !PRE! !ARGS! !DIAGSET!
rem Marked only once victory.exe came back: the pre-compile ran to its end
rem (closing the window ends this file too, and the next start does it
rem again). It is not done again until the build, the driver, the speed
rem settings or the recorded pipelines change.
if "!DO_PRELOAD!"=="1" (
  > "%HOME_V%\launcher-preloaded.cmd" (
    echo set "P_KEY=!PKEY!"
    echo set "P_BOOKKB=!BOOKKB!"
  )
)
set "AFTER="
for /f "delims=" %%F in ('dir /b /o-d "%~dp0crash-*.log" 2^>nul') do if not defined AFTER set "AFTER=%%F"
if defined AFTER if not "!AFTER!"=="!BEFORE!" (
  echo.
  echo The game crashed. Send these two files from this folder:
  echo   !AFTER!
  echo   !AFTER:.log=.dmp!
  echo.
  pause
)
endlocal
exit /b 0

rem ===================================================================

:defaults
rem the whole RTX 4070 SUPER profile
set "C_CONSOLE=x"
set "C_RES=1440"
set "C_WIN=full"
set "C_MFG=0"
call :tuned
exit /b 0

:tuned
rem the speed part of the profile: DLSS Balanced, frame generation not
rem loaded (real frames only), the 30 cap, the fast switches, no ray
rem tracing, extra pre-compiling only when asked
set "C_DLSS=balanced"
set "C_FG=none"
set "C_FPS=30"
set "C_FAST=1"
set "C_RT=0"
set "C_PRELOAD=off"
set "C_TUNED=%PROFILE%"
exit /b 0

:remember
(
  echo set "C_CONSOLE=%C_CONSOLE%"
  echo set "C_RES=%C_RES%"
  echo set "C_DLSS=%C_DLSS%"
  echo set "C_FG=%C_FG%"
  echo set "C_FPS=%C_FPS%"
  echo set "C_FAST=%C_FAST%"
  echo set "C_RT=%C_RT%"
  echo set "C_WIN=%C_WIN%"
  echo set "C_PRELOAD=%C_PRELOAD%"
  echo set "C_TUNED=%C_TUNED%"
  echo set "C_MFG=%C_MFG%"
) > "%LAST%" 2>nul
exit /b 0

:write_settings
set "SETS=%HOME_V%\victory-settings.txt"
set "KEYS=%HOME_V%\launcher-keys.tmp"
rem Every key this launcher decides, as "NAME=" line starts: removed from the
rem file first, so a switch that is off now (plain speed, ray tracing off)
rem does not stay on from an earlier start.
rem (Also what the perf-4070s launcher wrote, gone from this base: not left behind.)
> "%KEYS%" (
  for %%K in (VICTORY_MENU_RES VICTORY_MENU_DLSS VICTORY_MENU_FRAMEGEN VICTORY_MENU_FPS VICTORY_MENU_CONSOLE) do echo %%K=
  for %%K in (VICTORY_FULLSCREEN VICTORY_MFG_UNLOCKER VICTORY_BVH_BUILDER) do echo %%K=
  for %%S in (!FASTSET!) do for /f "delims==" %%K in ("%%~S") do echo %%K=
  for %%K in (VICTORY_HDR VICTORY_DISPLAY_WIDE VICTORY_RT_NATIVE VICTORY_UI_LETTERBOX VICTORY_REFLEX VICTORY_PIPELINE_SAMPLER_TABLE) do echo %%K=
  for %%K in (VICTORY_TEXTURE_LOOK_ONCE VICTORY_DSTORAGE_STATS VICTORY_D3D12_BACKGROUND VICTORY_HELPER_PRIORITY VICTORY_ALLOCATOR_TRIM) do echo %%K=
  for %%K in (VICTORY_PIPELINE_WAIT_ONCE VICTORY_PIPELINE_WAIT_BACKLOG VICTORY_PIPELINE_SLOW_WORKERS VICTORY_TEXTURE_READ_AHEAD VICTORY_STAGING_NO_ZERO) do echo %%K=
  for %%K in (VICTORY_SEND_COPIED_FIND VICTORY_FILES_BUFFERED VICTORY_MEMORY_FRESH VICTORY_MEMORY_ARENAS_AHEAD VICTORY_MEMORY_QUIET) do echo %%K=
  for %%K in (VICTORY_MEMORY_LAND_SENT VICTORY_MEMORY_ASK_RUNS VICTORY_MEMORY_LEAN VICTORY_MEMORY_DIRTY VICTORY_MEMORY_BUFFER_FAULTS) do echo %%K=
  for %%K in (VICTORY_MEMORY_FAULT_PAGES VICTORY_REFRESH_PROBE_US VICTORY_DECLARE_ACROSS_LISTS VICTORY_REFRESH_PROBE_TEXTURES VICTORY_REFRESH_SPLIT) do echo %%K=
  for %%K in (VICTORY_WAIT_SPLIT VICTORY_PIPELINE_PIECES VICTORY_PIPELINE_PIECES_REFUSE_UNTRANSLATED VICTORY_PIPELINE_PIECES_ONLY VICTORY_REFRESH_SET) do echo %%K=
  for %%K in (VICTORY_TITLE_WRITE_RANGE VICTORY_UNDER_PARTS VICTORY_SEND_THREAD) do echo %%K=
)
rem (Case-sensitive on purpose: findstr misses lines with /i and several
rem search strings of different lengths. victory.exe writes the names in capitals.)
if exist "%SETS%" (
  findstr /v /b /l /g:"%KEYS%" "%SETS%" > "%SETS%.tmp" 2>nul
) else (
  > "%SETS%.tmp" echo # Saved by the F1 menu; applied over the play settings at every start ^(an empty value: unset^).
)
set "M_CONSOLE=series-x"
if "%C_CONSOLE%"=="s" set "M_CONSOLE=series-s"
set "M_FG=0"
if not "%C_FG%"=="ready" if not "%C_FG%"=="none" set "M_FG=%C_FG%"
>> "%SETS%.tmp" (
  echo VICTORY_MENU_CONSOLE=!M_CONSOLE!
  echo VICTORY_MENU_RES=%C_RES%
  echo VICTORY_MENU_DLSS=%C_DLSS%
  echo VICTORY_MENU_FRAMEGEN=!M_FG!
  echo VICTORY_MENU_FPS=%C_FPS%
  for %%S in (!MINE!) do echo %%~S
)
move /y "%SETS%.tmp" "%SETS%" >nul
del "%KEYS%" >nul 2>nul
exit /b 0

:want_preload
rem Sets DO_PRELOAD (1: victory.exe play --preload) and WHY.
rem victory.exe's preload translates every shader of the game into the shader
rem cache, builds every pipeline the game made in earlier runs
rem (known-pipelines.bin, written by every run) in child processes, and puts
rem those it needs while loading into the pipeline library. It runs with this
rem start's settings, as the translations depend on them.
set "DO_PRELOAD=0"
set "WHY="
rem the key: this victory.exe's bytes, the NVIDIA driver, and the settings
rem that change what is translated and built
set "XHASH="
for /f "skip=1 delims=" %%H in ('certutil -hashfile "%VX%" SHA256 2^>nul') do if not defined XHASH set "XHASH=%%H"
if defined XHASH set "XHASH=!XHASH: =!"
set "DRV=unknown"
for /f "delims=" %%D in ('nvidia-smi --query-gpu^=driver_version --format^=csv^,noheader 2^>nul') do if "!DRV!"=="unknown" set "DRV=%%D"
set "DRV=!DRV: =!"
set "PKEY=!XHASH!-!DRV!-%C_CONSOLE%%C_FAST%%C_RT%"
rem the pipelines recorded so far, in KB
set "CACHE=%HOME_V%\cache"
if defined VICTORY_CACHE_DIR set "CACHE=%VICTORY_CACHE_DIR%"
set "BZ="
for /f "delims=" %%F in ('dir /s /b "%CACHE%\known-pipelines.bin" 2^>nul') do set "BZ=%%~zF"
set "BOOKKB=0"
if defined BZ set "BOOKKB=!BZ:~0,-3!"
if "!BOOKKB!"=="" set "BOOKKB=0"
if "%FORCE_PRELOAD%"=="1" (
  set "DO_PRELOAD=1"
  set "WHY=asked for."
  exit /b 0
)
if /i "%C_PRELOAD%"=="off" exit /b 0
if /i "%C_PRELOAD%"=="always" (
  set "DO_PRELOAD=1"
  set "WHY=set to every start."
  exit /b 0
)
set "P_KEY="
set "P_BOOKKB=0"
if exist "%HOME_V%\launcher-preloaded.cmd" call "%HOME_V%\launcher-preloaded.cmd"
if not "!P_KEY!"=="!PKEY!" (
  set "DO_PRELOAD=1"
  set "WHY=a new victory.exe, a new NVIDIA driver, or other speed settings."
  exit /b 0
)
rem The game recorded a tenth more pipelines (and at least 512 KB) since the
rem last pre-compile: after the first sessions of a new build, or new places.
set /a "GROWN=P_BOOKKB + P_BOOKKB / 10 + 512" 2>nul
if !BOOKKB! GTR !GROWN! (
  set "DO_PRELOAD=1"
  set "WHY=the game recorded new pipelines since the last time."
)
exit /b 0

:check_fg
rem DLSS frame generation wants hardware-accelerated GPU scheduling.
set "HAGS="
for /f "tokens=3" %%V in ('reg query "HKLM\SYSTEM\CurrentControlSet\Control\GraphicsDrivers" /v HwSchMode 2^>nul ^| findstr /i HwSchMode') do set "HAGS=%%V"
if not "!HAGS!"=="0x2" (
  echo.
  echo NOTE: hardware-accelerated GPU scheduling looks off. DLSS frame generation needs it:
  echo       Windows Settings, System, Display, Graphics, Default graphics settings, on,
  echo       then restart the PC.
)
rem 3x and more need an RTX 50, or MFG Unlocker.
if "%C_MFG%"=="1" exit /b 0
if "%C_FG%"=="2" exit /b 0
if "%C_FG%"=="ready" exit /b 0
set "GPU=unknown"
for /f "delims=" %%G in ('nvidia-smi --query-gpu^=name --format^=csv^,noheader 2^>nul') do if "!GPU!"=="unknown" set "GPU=%%G"
if "!GPU:RTX 50=!"=="!GPU!" (
  echo.
  echo NOTE: %C_FG%x frame generation needs an RTX 50 card ^(this one: !GPU!^), or MFG Unlocker
  echo       ^(PLAY.cmd, C, step 5^). Without it the RTX 4070 SUPER does 2x.
)
exit /b 0

:stage_mfg
rem victory.exe loads %HOME_V%\mfg-unlocker\MFGUnlocker.dll and downloads it
rem there when it is missing (play.rs, mfg_dll). A copy beside this file is
rem put there instead, only if it is the v1.7.2 file victory.exe would fetch
rem (the SHA-256 the mod's author published, scripts\get-mfg-unlocker.ps1).
set "MFG_TO=%HOME_V%\mfg-unlocker"
if exist "%MFG_TO%\MFGUnlocker.dll" exit /b 0
if not exist "%~dp0MFGUnlocker.dll" exit /b 0
set "SUM="
for /f "skip=1 delims=" %%H in ('certutil -hashfile "%~dp0MFGUnlocker.dll" SHA256 2^>nul') do if not defined SUM set "SUM=%%H"
if defined SUM set "SUM=!SUM: =!"
if /i "!SUM!"=="a9b1c01727fa72763bef8f604e44ec165ce1c98272de00719572b766a11cf28f" (
  if not exist "%MFG_TO%" mkdir "%MFG_TO%" >nul 2>nul
  copy /y "%~dp0MFGUnlocker.dll" "%MFG_TO%\" >nul
  echo MFG Unlocker v1.7.2 taken from this folder ^(checked^).
) else (
  echo MFGUnlocker.dll in this folder is not the v1.7.2 file; victory.exe downloads that one instead.
)
exit /b 0

:show
set "S_RES=%C_RES%"
if "%C_RES%"=="1440" set "S_RES=2560x1440"
if "%C_RES%"=="1080to1440" set "S_RES=1920x1080 upscaled to 2560x1440"
if "%C_RES%"=="4k" set "S_RES=3840x2160"
if /i "%C_CONSOLE%"=="s" set "S_RES=1920x1080 (Series S)"
set "S_FG=%C_FG%x, on from the start"
if "%C_FG%"=="ready" set "S_FG=ready, switch on in F1"
if "%C_FG%"=="none" set "S_FG=not loaded"
if "%C_MFG%"=="1" if not "%C_FG%"=="none" set "S_FG=!S_FG!, MFG Unlocker"
if "%C_DLSS%"=="off" set "S_FG=off (needs DLSS)"
set "S_FPS=%C_FPS%"
if "%C_FPS%"=="1000" set "S_FPS=none"
set "S_SPEED=plain"
if "%C_FAST%"=="1" set "S_SPEED=fast"
set "S_RT=off"
if "%C_RT%"=="1" set "S_RT=on"
set "S_WIN=fullscreen, no border"
if "%C_WIN%"=="window" set "S_WIN=in a window"
set "S_PRE=only when asked (P)"
if /i "%C_PRELOAD%"=="auto" set "S_PRE=automatic, when needed"
if /i "%C_PRELOAD%"=="always" set "S_PRE=every start"
if /i "%C_PRELOAD%"=="off" set "S_PRE=never"
echo   Resolution      !S_RES!
echo   Window          !S_WIN!
if /i "%C_CONSOLE%"=="s" (echo   Console         Series S) else (echo   Console         Series X)
echo   DLSS            %C_DLSS%
echo   Frame gen       !S_FG!
echo   Frame cap       !S_FPS!
echo   Ray tracing     !S_RT!
echo   Speed           !S_SPEED!
echo   Pre-compiling   !S_PRE!
exit /b 0

:win10
if not exist "%HERE%victory-win10.exe" (
  echo Windows 10: victory-win10.exe is missing next to this file; the game may not start.
  goto :eof
)
if not exist "%HERE%D3D12\D3D12Core.dll" (
  cls
  echo Windows 10 needs Microsoft's newer D3D12 runtime for this game
  echo ^(the D3D12 Agility SDK, about 35 MB^), from Microsoft's own NuGet:
  echo   https://www.nuget.org/packages/Microsoft.Direct3D.D3D12/1.620.2
  echo It goes into a D3D12 folder next to this file, once.
  set "A="
  set /p A=Download it now? [Y/n]:
  if /i "!A!"=="n" goto :eof
  set "PKG=%TEMP%\victory-d3d12"
  if exist "!PKG!" rd /s /q "!PKG!"
  mkdir "!PKG!"
  "%SystemRoot%\System32\curl.exe" -L --fail -o "!PKG!\d3d12.nupkg" "https://www.nuget.org/api/v2/package/Microsoft.Direct3D.D3D12/1.620.2"
  "%SystemRoot%\System32\tar.exe" -xf "!PKG!\d3d12.nupkg" -C "!PKG!" build/native/bin/x64/D3D12Core.dll
  rem only Microsoft's file goes in: its SHA-256 is checked first
  set "SUM="
  for /f "skip=1 delims=" %%H in ('certutil -hashfile "!PKG!\build\native\bin\x64\D3D12Core.dll" SHA256 2^>nul') do if not defined SUM set "SUM=%%H"
  set "SUM=!SUM: =!"
  if /i "!SUM!"=="70a6d47d335b4a15180544c01a35b84474522a369dc582d85fe057313a3aeaa0" (
    if not exist "%HERE%D3D12" mkdir "%HERE%D3D12"
    copy /y "!PKG!\build\native\bin\x64\D3D12Core.dll" "%HERE%D3D12\" >nul
    echo Done.
  ) else (
    echo The download did not work or is not Microsoft's file. Starting without it.
    pause
  )
  rd /s /q "!PKG!" 2>nul
)
if exist "%HERE%D3D12\D3D12Core.dll" set "VX=%HERE%victory-win10.exe"
goto :eof
