@echo off
rem VIctory-NVIDIA-RT launcher, tuned for an RTX 4070 SUPER (12 GB) with an
rem Intel i7-12700KF and 32 GB. Pick resolution, DLSS, frame generation, HDR,
rem shader pre-compiling and more.
rem Put this file and victory.exe next to your own game_scarlett_master.exe. ASCII only.
rem   PLAY.cmd           menu (Enter on the first screen starts with your last choices)
rem   PLAY.cmd last      start with your last choices, no questions
rem   PLAY.cmd preload   pre-compile every shader and pipeline now, then start
rem   PLAY.cmd diag      your last choices with victory-diag.exe (measuring)
rem   PLAY.cmd diag-plain  the same, title memory copied without the page
rem                      guard: for timing only, it can crash
rem   PLAY.cmd profile   your last choices with victory-diag.exe and the
rem                      sampling profiler: profile.txt next to this file,
rem                      from 2 to 5 minutes in (play in a busy street)
setlocal EnableDelayedExpansion
set "VX=%~dp0victory.exe"
set "HOME_V=%LOCALAPPDATA%\victory"
rem victory.exe keeps everything in VICTORY_HOME when it is set; so does this file.
if defined VICTORY_HOME set "HOME_V=%VICTORY_HOME%"
set "LAST=%HOME_V%\launcher-last.cmd"
set "PROFILE=4070s-8"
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
rem profile's once, the picture choices (size, window, HDR, interface) stay.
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
if /i "%~1"=="profile" (set "DIAGRUN=1" & set "DIAGSET=--set VICTORY_WARMUP_RESTART=0 --set VICTORY_PROFILE=120,180,5,%~dp0profile.txt")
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
echo   VIctory-NVIDIA-RT     RTX 4070 SUPER profile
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
echo 1/11  Resolution (output)
echo   1. 2560x1440  16:9                        (recommended)
echo   2. 1920x1080 rendered, upscaled to 2560x1440
echo   3. 3840x2160  16:9  (4K; too heavy for a 12 GB card with frame generation)
echo   4. 5120x1440  32:9  super ultrawide
echo   5. 3440x1440  21:9  ultrawide
echo   6. other width, 1440 high (2560 to 7680, in steps of 8)
set "A="
set /p A=Choice [1]:
if "%A%"=="" set A=1
set "C_WIDE="
if "%A%"=="1" set "C_RES=1440"
if "%A%"=="2" set "C_RES=1080to1440"
if "%A%"=="3" set "C_RES=4k"
if "%A%"=="4" set "C_RES=wide"
if "%A%"=="5" set "C_RES=1440" & set "C_WIDE=3440x1440"
if "%A%"=="6" (
  set "C_RES=1440"
  set "C_W="
  set /p C_W=Width, for example 3840:
)
if "%A%"=="6" set "C_WIDE=!C_W!x1440"

rem ---- 2. window ----
cls
echo 2/11  Window
echo   1. Fullscreen, no border   (recommended; fills the whole screen)
echo   2. In a window
set "A="
set /p A=Choice [1]:
set "C_WIN=full"
if "%A%"=="2" set "C_WIN=window"

rem ---- 3. console profile ----
cls
echo 3/11  Console profile
echo   1. Series X   (default: the full-detail profile)
echo   2. Series S   (1280x720 inside, much softer; try it only if Series X stays below 25 fps)
set "A="
set /p A=Choice [1]:
set "C_CONSOLE=x"
if "%A%"=="2" set "C_CONSOLE=s"

rem ---- 4. DLSS ----
rem Balanced on the 12 GB card: in towns the CPU sets the frame rate either
rem way, but on open water the card does (about 21 fps at Quality on a 4070
rem SUPER), and frame generation needs some of the card's time and memory too.
cls
echo 4/11  DLSS upscaling   (the scene's size: Series X at 2560x1440 / Series S at 1920x1080)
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
echo 5/11  DLSS frame generation   (needs DLSS on; the RTX 4070 SUPER does 2x, 3x-4x with MFG Unlocker)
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
echo 5/11  MFG Unlocker   (a mod, not ours: github.com/dashdogy/MFG-Unlocker)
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

rem ---- 6. reflex ----
cls
echo 6/11  NVIDIA Reflex   (lower input lag; always on with frame generation)
echo   1. On + boost   (recommended)
echo   2. On
echo   3. Off          (frame generation still turns it on)
set "A="
set /p A=Choice [1]:
set "C_REFLEX=boost"
if "%A%"=="2" set "C_REFLEX=on"
if "%A%"=="3" set "C_REFLEX=off"

rem ---- 7. HDR ----
cls
echo 7/11  HDR10   (turn Windows HDR on first)
echo   1. Off
echo   2. On
set "A="
set /p A=Choice [1]:
set "C_HDR=0"
if "%A%"=="2" set "C_HDR=1"

rem ---- 8. frame rate cap ----
rem 30 is the title's own frame interval: frames then start every 33.3 ms, so
rem time the layer has to spare in a light frame is not spent racing ahead and
rem the frame times stay even.
cls
echo 8/11  Frame rate cap   (frames rendered; frame generation shows twice as many)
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

rem ---- 9. interface on wide screens ----
cls
echo 9/11  Menus and interface on ultrawide screens   (16:9 screens: no difference)
echo   1. Kept 16:9 in the middle, black bars   (recommended)
echo   2. Stretched over the whole width
set "A="
set /p A=Choice [1]:
set "C_UI=band"
if "%A%"=="2" set "C_UI=stretch"

rem ---- 10. speed and experiments ----
cls
echo 10/11  Speed settings
echo   1. Fast: pipelines from pieces, parallel submitting thread   (recommended)
echo   2. Plain: the official release's settings only
echo   3. Fast + the game's own ray tracing   (EXPERIMENTAL: 5-8 fps on an RTX 5090, less here)
echo   4. Max: Fast, and the game's writes to watched memory done without a
echo      fault (EXPERIMENTAL: fewer stalls; if it crashes or glitches, use 1)
echo   5. Max, and parts of the game's memory read by the card directly, with
echo      no copy (VERY EXPERIMENTAL: the console's one memory; may crash or
echo      lose the device; if so, use 4)
set "A="
set /p A=Choice [1]:
set "C_FAST=1" & set "C_RT=0" & set "C_MAX=0" & set "C_INPLACE=0"
if "%A%"=="2" set "C_FAST=0"
if "%A%"=="3" set "C_RT=1"
if "%A%"=="4" set "C_MAX=1"
if "%A%"=="5" (set "C_MAX=1" & set "C_INPLACE=1")

rem ---- 11. shader pre-compiling ----
cls
echo 11/11  Shader pre-compiling before the game starts
echo   Every shader of the game is translated and the pipelines from earlier runs
echo   are built before the game window opens, so it does not stutter while you play.
echo   1. Automatic   (recommended: when victory.exe, the NVIDIA driver or these
echo                   settings changed, or the game recorded many new pipelines)
echo   2. Every start (slow to start)
echo   3. Never       (the game compiles while you play, and stutters)
set "A="
set /p A=Choice [1]:
set "C_PRELOAD=auto"
if "%A%"=="2" set "C_PRELOAD=always"
if "%A%"=="3" set "C_PRELOAD=off"

call :remember

:go
rem ---- the switches of the fast setting, name=value ----
set "FASTSET="VICTORY_PIPELINE_WAIT_ONCE=1" "VICTORY_PIPELINE_WAIT_BACKLOG=64" "VICTORY_PIPELINE_SLOW_WORKERS=8""
rem (VICTORY_TEXTURE_LOOK_ONCE left out here: a texture written by a way the
rem guard cannot see shows older bytes to the second sampling of a frame,
rem texture.rs; its saving is under a millisecond in ordinary frames.)
set "FASTSET=!FASTSET! "VICTORY_TEXTURE_READ_AHEAD=1" "VICTORY_STAGING_NO_ZERO=1""
set "FASTSET=!FASTSET! "VICTORY_SEND_COPIED_FIND=1" "VICTORY_FILES_BUFFERED=1""
set "FASTSET=!FASTSET! "VICTORY_MEMORY_FRESH=1" "VICTORY_MEMORY_ARENAS_AHEAD=1" "VICTORY_MEMORY_QUIET=1""
set "FASTSET=!FASTSET! "VICTORY_MEMORY_LAND_SENT=1" "VICTORY_MEMORY_ASK_RUNS=1" "VICTORY_MEMORY_LEAN=1""
set "FASTSET=!FASTSET! "VICTORY_MEMORY_DIRTY=1" "VICTORY_MEMORY_BUFFER_FAULTS=1" "VICTORY_MEMORY_FAULT_PAGES=40000""
set "FASTSET=!FASTSET! "VICTORY_REFRESH_PROBE_US=300" "VICTORY_DECLARE_ACROSS_LISTS=1" "VICTORY_REFRESH_PROBE_TEXTURES=1""
set "FASTSET=!FASTSET! "VICTORY_REFRESH_SPLIT=1" "VICTORY_WAIT_SPLIT=1""
set "FASTSET=!FASTSET! "VICTORY_PIPELINE_PIECES=1" "VICTORY_PIPELINE_PIECES_REFUSE_UNTRANSLATED=1" "VICTORY_PIPELINE_PIECES_ONLY=graphics""
set "FASTSET=!FASTSET! "VICTORY_REFRESH_SET=1" "VICTORY_TITLE_WRITE_RANGE=1" "VICTORY_UNDER_PARTS=1" "VICTORY_SEND_THREAD=1""
rem The layer's threads a frame waits for, above normal priority: on the
rem 12700KF the title's own threads otherwise hold the cores while they wait
rem (cores.rs; foxhound measured a cutscene's worst second 74.8 -> 63.8 ms).
rem Newer builds set it themselves; rt-test-11's exe reads it but does not.
set "FASTSET=!FASTSET! "VICTORY_HELPER_PRIORITY=1""
rem (VICTORY_D3D12_BACKGROUND=0 left out again: with it, a run on an RTX 4070
rem SUPER, 28 Nov, had the card busy 30-55 ms a frame in the Series S
rem profile at DLSS Performance; whether the shaders the driver keeps without
rem its background work are the slower ones was never measured, and on is
rem what the driver does by default.)
rem Command allocators taken anew every 30 s (VICTORY_ALLOCATOR_TRIM=1,
rem host.rs): an allocator never gives back the most its list ever recorded,
rem about 2.3 GB of RAM held for the run; with 32 GB a long session otherwise
rem nears paging, which is a stutter of its own. The old ones go behind the
rem submissions still running.
set "FASTSET=!FASTSET! "VICTORY_ALLOCATOR_TRIM=1""
rem Title buffer copies in the card's memory up to 1.5 GB, not the 512 MB a
rem card of 12 GB or less gets by default (shadow.rs, card_limits): in the
rem PC's memory every load, store and atomic a shader makes on them crosses
rem the bus. edsuuu/VI-BR-PORT 389b9747 measured 1 GB on an 8 GB card, 17 ->
rem 18-19 fps. On the RTX 4070 SUPER (diagnostics build, Series S, same place,
rem 29 Nov): 1 GB with BAR windows 17-19 fps, preparing 42-47 ms; 512 MB
rem without them 11-14 fps, 53-65 ms. 1536 is VictoryUnified 2.0.0's value;
rem with frame generation not loaded the card used about 8 GB of 10.6.
set "FASTSET=!FASTSET! "VICTORY_CARD_BUFFERS_MB=1536""
rem Windows (title memory outside buffers) in card memory the CPU maps, up to
rem 1 GB (VICTORY_WINDOWS_BAR_MB, shadow.rs): needs Resizable BAR on in the
rem BIOS; without it the layer says so in its log and nothing changes. A
rem captured frame took 32 ms instead of 36; VictoryUnified runs 1024.
set "FASTSET=!FASTSET! "VICTORY_WINDOWS_BAR_MB=1024""
rem Six threads translate the title's command lists, not eight (list/thin.rs,
rem VICTORY_THIN_THREADS): in a run on the RTX 4070 SUPER (29 Nov) they took
rem 212 ms of CPU time a frame, beside a submitting thread busy 41.7 of 42 ms,
rem on a CPU of 8 fast cores. VictoryUnified 2.0.0 measured 6 / 8 / 12 / 16
rem threads at 50.2 / 60.2 / 63.1 / 71.5 ms a frame (4: as 6), and ships 6.
set "FASTSET=!FASTSET! "VICTORY_THIN_THREADS=6""
rem A write fault on a watched block opens it without the guards' lock
rem (VICTORY_FAULT_UNLOCKED, watch.rs; off by default). In the profile of
rem 29 Nov (RTX 4070 SUPER, 12700KF, this build's diagnostics twin) about
rem 8,000 samples of all threads waited for that lock: 5,126 the game's own
rem threads in its fault handler, 1,378 the helpers doing the refreshes,
rem 899 the submitting thread (8.6 % of its time, about 3.6 ms a frame);
rem the holders were mostly the faults' own protection changes.
set "FASTSET=!FASTSET! "VICTORY_FAULT_UNLOCKED=1""
rem Max only: the game's memcpy/memmove/memset and its single faulting
rem stores put their bytes in beside the guards (titlewrite.rs,
rem VICTORY_COPY_BESIDE / VICTORY_STORE_BESIDE; off by default). The block
rem stays read-only, so neither the fault's protection change (about 5 us,
rem one at a time process-wide) nor the next re-guarding is made: run
rem faults-1 had 590 write faults a frame and as many re-protections. A
rem store it does not understand opens the block as before. Unmeasured in
rem this game on this PC, hence its own choice.
set "MAXSET="VICTORY_COPY_BESIDE=1" "VICTORY_STORE_BESIDE=1""
rem Max, from the busy street of 29 Nov 21:26 (Max on: 15-19 fps, the
rem submitting thread 48 ms a frame):
rem - VICTORY_FRONT_FEW=64 (host.rs): a flush in front of the steps of more
rem   than 64 copies asks "nothing new" on the kept threads beside the
rem   refreshes; at 256 every one of the 32 flushes a frame (about 195 copies
rem   each) asked all of them one after the other on the submitting thread:
rem   6,191 polls, 5.27 ms a frame.
rem - VICTORY_SEND_BESIDE=1 (host/send.rs): the bytes sent up to the copies in
rem   the card's memory are copied on the kept threads while the list that
rem   sends them is recorded (2.99 ms and 2.22 ms a frame, one after the
rem   other until now), and waited for before that list goes to the card.
rem   (VICTORY_WIDE_SPIN=100 and VICTORY_WIDE_THREADS=8 were here from 21:48
rem   to 23:39: the fork-joins' wait stayed 3.3-3.8 ms a frame with them, as
rem   before, and threads kept awake take cores from the game's own: in the
rem   23:39 run the submitting thread's preparing fell 3 ms in busy frames
rem   and the frame did not, the game's own part growing 13.8 -> 15.7 ms.)
set "MAXSET=!MAXSET! "VICTORY_FRONT_FEW=64" "VICTORY_SEND_BESIDE=1""
rem - VICTORY_CARD_AWAKE=0 (host/awake.rs; this release starts it at 1): the
rem   compute job kept running between submissions to hold the card's clocks
rem   up took a tenth of the card on an RTX 3090 Ti (KyleS98/VIctory-Neo,
rem   docs/neo-changes.md item 4, which turned it off). In the 23:39 run the
rem   card had become a limit in busy frames (8.9 ms of a 59 ms frame on the
rem   GPU, the submitting thread waiting for it 5.1 ms). For the clocks, set
rem   the NVIDIA Control Panel's Power management mode to "Prefer maximum
rem   performance" for victory.exe.
set "MAXSET=!MAXSET! "VICTORY_CARD_AWAKE=0""
rem - VICTORY_INPLACE_PROBE=1 (inplace.rs; a diagnostic): once at the start
rem   a probe of what this PC's driver allows on 64 MB of our own memory, and
rem   30 and 150 seconds in a census of how much of the title memory the
rem   card copies could be opened in place. It opens none of the game's.
rem   (Done: the 22:27 census found 360 MB that could go in place, the
rem   4 GB page pool refused. Left out of Max since.)
rem Choice 5 only: VICTORY_INPLACE=1 (inplace.rs; 0 by default). Windows of
rem title memory outside buffers, in private memory committed whole, are
rem opened as a host heap and the card reads and writes them where they
rem are: no host copy, no refresh, no copy-back for them (the refreshes are
rem the biggest part of the submitting thread, 11-13 ms a frame in busy
rem streets). Not stage 2 (title buffers too): its file says not to
rem combine it with VICTORY_LATE_WAIT, which this release sets. Never run in
rem this game that we know of.
set "INPLACESET="VICTORY_INPLACE=1""

rem ---- this start's switches, name=value (beside the fast ones) ----
set "MINE="VICTORY_HDR=%C_HDR%" "VICTORY_PIPELINE_SAMPLER_TABLE=1""
if not "%C_WIDE%"=="" set "MINE=!MINE! "VICTORY_DISPLAY_WIDE=%C_WIDE%""
if "%C_UI%"=="stretch" set "MINE=!MINE! "VICTORY_UI_LETTERBOX=0""
if not "%C_REFLEX%"=="off" set "MINE=!MINE! "VICTORY_REFLEX=%C_REFLEX%""
if "%C_WIN%"=="full" (set "MINE=!MINE! "VICTORY_FULLSCREEN=1"") else (set "MINE=!MINE! "VICTORY_FULLSCREEN=0"")
if "%C_RT%"=="1" set "MINE=!MINE! "VICTORY_RT_NATIVE=1""
if "%C_MFG%"=="1" if not "%C_FG%"=="none" set "MINE=!MINE! "VICTORY_MFG_UNLOCKER=1""
if "%C_FAST%"=="1" set "MINE=!MINE! !FASTSET!"
if "%C_MAX%"=="1" set "MINE=!MINE! !MAXSET!"
if "%C_INPLACE%"=="1" set "MINE=!MINE! !INPLACESET!"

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
rem settings (Quality, no fast switches, no sampler-table fix). The choices go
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
set "C_WIDE="
set "C_HDR=0"
set "C_UI=band"
set "C_WIN=full"
set "C_MFG=0"
call :tuned
exit /b 0

:tuned
rem the speed part of the profile: DLSS Balanced, frame generation not
rem loaded (real frames only), the 30 cap, Reflex with boost, the fast switches,
rem no ray tracing, shader pre-compiling when needed
set "C_DLSS=balanced"
set "C_FG=none"
set "C_FPS=30"
set "C_REFLEX=boost"
set "C_FAST=1"
set "C_RT=0"
set "C_MAX=0"
set "C_INPLACE=0"
set "C_PRELOAD=auto"
set "C_TUNED=%PROFILE%"
exit /b 0

:remember
(
  echo set "C_CONSOLE=%C_CONSOLE%"
  echo set "C_RES=%C_RES%"
  echo set "C_WIDE=%C_WIDE%"
  echo set "C_DLSS=%C_DLSS%"
  echo set "C_FG=%C_FG%"
  echo set "C_HDR=%C_HDR%"
  echo set "C_FPS=%C_FPS%"
  echo set "C_FAST=%C_FAST%"
  echo set "C_RT=%C_RT%"
  echo set "C_MAX=%C_MAX%"
  echo set "C_INPLACE=%C_INPLACE%"
  echo set "C_UI=%C_UI%"
  echo set "C_WIN=%C_WIN%"
  echo set "C_REFLEX=%C_REFLEX%"
  echo set "C_PRELOAD=%C_PRELOAD%"
  echo set "C_TUNED=%C_TUNED%"
  echo set "C_MFG=%C_MFG%"
) > "%LAST%" 2>nul
exit /b 0

:write_settings
set "SETS=%HOME_V%\victory-settings.txt"
set "KEYS=%HOME_V%\launcher-keys.tmp"
rem Every key this launcher decides, as "NAME=" line starts: removed from the
rem file first, so a switch that is off now (plain speed, Reflex off, no wide
rem size) does not stay on from an earlier start.
> "%KEYS%" (
  for %%K in (VICTORY_MENU_RES VICTORY_MENU_DLSS VICTORY_MENU_FRAMEGEN VICTORY_MENU_FPS VICTORY_MENU_CONSOLE) do echo %%K=
  for %%K in (VICTORY_HDR VICTORY_DISPLAY_WIDE VICTORY_RT_NATIVE VICTORY_UI_LETTERBOX VICTORY_FULLSCREEN VICTORY_REFLEX VICTORY_PIPELINE_SAMPLER_TABLE VICTORY_MFG_UNLOCKER) do echo %%K=
  for %%S in (!FASTSET!) do for /f "delims==" %%K in ("%%~S") do echo %%K=
  for %%S in (!MAXSET!) do for /f "delims==" %%K in ("%%~S") do echo %%K=
  for %%S in (!INPLACESET!) do for /f "delims==" %%K in ("%%~S") do echo %%K=
  for %%K in (VICTORY_WIDE_SPIN VICTORY_WIDE_THREADS VICTORY_INPLACE_PROBE) do echo %%K=
  for %%K in (VICTORY_PLACED_READS VICTORY_PLACED_FILLS VICTORY_ASK_FIRST VICTORY_WAIT_SPIN VICTORY_LAND_BEFORE_REMAP) do echo %%K=
  for %%K in (VICTORY_TEXTURE_LOOK_ONCE VICTORY_DSTORAGE_STATS VICTORY_D3D12_BACKGROUND) do echo %%K=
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
if "%C_RES%"=="wide" set "S_RES=5120x1440 (32:9)"
if not "%C_WIDE%"=="" set "S_RES=%C_WIDE%"
set "S_FG=%C_FG%x, on from the start"
if "%C_FG%"=="ready" set "S_FG=ready, switch on in F1"
if "%C_FG%"=="none" set "S_FG=not loaded"
if "%C_MFG%"=="1" if not "%C_FG%"=="none" set "S_FG=!S_FG!, MFG Unlocker"
if "%C_DLSS%"=="off" set "S_FG=off (needs DLSS)"
set "S_FPS=%C_FPS%"
if "%C_FPS%"=="1000" set "S_FPS=none"
set "S_REFLEX=on + boost"
if "%C_REFLEX%"=="on" set "S_REFLEX=on"
if "%C_REFLEX%"=="off" set "S_REFLEX=off (on with frame generation)"
set "S_HDR=off"
if "%C_HDR%"=="1" set "S_HDR=on"
set "S_SPEED=plain"
if "%C_FAST%"=="1" set "S_SPEED=fast"
if "%C_RT%"=="1" set "S_SPEED=fast + ray tracing (experimental)"
if "%C_MAX%"=="1" set "S_SPEED=max (experimental)"
if "%C_INPLACE%"=="1" set "S_SPEED=max + memory in place (very experimental)"
set "S_WIN=fullscreen, no border"
if "%C_WIN%"=="window" set "S_WIN=in a window"
set "S_UI=16:9 in the middle"
if "%C_UI%"=="stretch" set "S_UI=stretched"
set "S_PRE=automatic, when needed"
if /i "%C_PRELOAD%"=="always" set "S_PRE=every start"
if /i "%C_PRELOAD%"=="off" set "S_PRE=never"
echo   Resolution      !S_RES!
echo   Window          !S_WIN!
if /i "%C_CONSOLE%"=="s" (echo   Console         Series S) else (echo   Console         Series X)
echo   DLSS            %C_DLSS%
echo   Frame gen       !S_FG!
echo   Reflex          !S_REFLEX!
echo   HDR10           !S_HDR!
echo   Frame cap       !S_FPS!
echo   Wide interface  !S_UI!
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
