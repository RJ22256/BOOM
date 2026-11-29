# perf-4070s: where the frame goes on an RTX 4070 SUPER, and what is next

The `perf-4070s` branch, tuned for one PC: RTX 4070 SUPER (12 GB), Intel
i7-12700KF (8 fast and 4 slow cores, 20 threads), 32 GB of RAM, Windows 11.
This file says what the player's logs of 28-29 November showed, what changed
because of them, what was tried and left out, and what comes next. Numbers are
from those logs unless another source is named; nothing here was measured
twice under the same conditions, so take a difference of a frame or two a
second as noise.

## The vnv-merge branch (29 Nov)

`vnv-merge` takes trustno1-coder/VIctory-NVIDIA v2026.11.29.01 (490 community
pull requests; ray tracing at 25+ fps on an RTX 5070 12 GB by its notes, 9-14
before) as its base, with this repository's mimalloc, fat LTO and x86-64-v3,
the build workflow and a launcher for that base's switches. `perf-4070s`, the
line below, stays as it was. The base has no parallel submitting thread
(`VICTORY_SEND_THREAD`), no pipelines from pieces and none of the memory
switches of `perf-4070s`'s fast set, nor HDR, ultrawide or Reflex settings;
which line is faster on the 12700KF is for a run to say.

On top of the release's own tuned defaults, the launcher's fast set adds, all
off by default in the code:

- `VICTORY_PLACED_READS=1`: on an RTX 4070 SUPER (runs v2q and cloud4, 27
  Nov, the opening's boat cutscene) the refusals it removes cost 9-14 ms of
  every frame of the submitting thread, at 37.9 ms a frame.
- `VICTORY_PLACED_FILLS=1`: on an RTX 3060 12 GB, waits for flights 72 ->
  0.1 ms, median frame 192.6 -> 100.8 ms.
- `VICTORY_FAULT_UNLOCKED=1`: for the guards' lock of the profile below.
- `VICTORY_ASK_FIRST=1`: the write watch's asking (4.3-5.4 ms a frame on the
  frame's thread) begun on its own thread beside the planning (5.8-18.5 ms).
- `VICTORY_WAIT_SPIN=200`: the submitting thread waits awake for its helpers'
  last piece, 200 us at most; asleep it was woken late, 2-4 ms a frame.
- Left out: `VICTORY_WC_BAR` (one copy in BAR memory for write-combined
  buffers): the family of `VICTORY_WC_NO_BACK` without its size floor, which
  took a 4070 SUPER's cutscenes near black (stale exposure read back).
- `VICTORY_THIN_THREADS=6`, `VICTORY_CARD_BUFFERS_MB=1536`,
  `VICTORY_WINDOWS_BAR_MB=1024`, as before.

The launcher's Plain speed leaves them all out. F1 also has a "what limits
fps" box on this base.

## What the logs showed

Settings of the later runs: Series S, 1920x1080 output, DLSS Performance (a
960x540 scene: `render=[960, 540] output=[1920, 1080]` in the log), frame
generation not loaded, the launcher's fast switches.

**The card is not the limit.** With frame generation not loaded and other
programs closed, the frame waited 0-2 ms for the card. In the first run (frame
generation made ready, MFG Unlocker loaded, other programs using video memory)
the card's budget fell from 11.2 GB to about 9.6 GB, textures stopped fitting
("the card has no room" 1,338 times), about 5 GB of graphics memory sat in the
PC's RAM and the card was busy 30-55 ms a frame. Room on the card matters more
on this card than anything else on the GPU side.

**The submitting thread is the limit.** In the normal build it is busy 41.7 ms
of a 42 ms frame (about 24 fps). Its preparing, 39.4 ms a frame:

| Work | ms a frame |
|---|---|
| refreshes of host copies of title memory (13 of the "lists' steps") | 13.0 |
| planning steps done on the card (`VICTORY_CARD_STEPS=2`) | 6.4 |
| copies in the card's memory (`card_before`: take 2.4-2.8, sync list 1.2-1.6, its run 0.8, the compare 0.6, what changed 0.3-0.6) | 6.1 |
| nothing-new polls ahead of the steps (5,750 a frame, about 0.9 us each) | 5.0 |
| asking the write watch (17 askings, 197 kernel calls) | 4.2 |
| other list steps, copies and fills | about 5 |
| the rest (putting title bytes under flights' writes, heaps' records, after sending) | about 4 |

Beside it, on other threads, per frame: list translation (`VICTORY_THIN`, 8
threads) 211.7 ms of CPU time; the relay's landing thread 15.2 ms; the
submissions sent by their own thread 1.9 ms.

**The diagnostics build** (`victory-diag.exe`, copy statistics) adds, per frame:
the copies' moves 12-13.5 ms for 45-65 MB (the copy is already the
fault-safe `rep movsb`, `VICTORY_SAFE_COPY`, not `ReadProcessMemory`);
1,200-5,800 page faults; about 400 write-watch askings over 5.7-6.6 GB, 99 %
of it unchanged, 31-40 ms of all threads' time.

**Card memory pays.** Same place, diagnostics build:

| Settings | fps | preparing | copies |
|---|---|---|---|
| `VICTORY_CARD_BUFFERS_MB=1024`, `VICTORY_WINDOWS_BAR_MB=1024` | 17-19 | 42-47 ms | 17-19 ms |
| both at their defaults (512, off) | 11-14 | 53-65 ms | 18-24 ms |

## The profile (29 Nov, diagnostics build, 60 s of play)

`VICTORY_PROFILE=120,180,5,...` with `victory-diag.exe`, read against its
`victory-diag.pdb` with `llvm-symbolizer`. Every thread is sampled whether it
runs or waits; about 10,400 samples a thread.

The submitting thread (`victory-submit`), share of its samples:

| Where | share |
|---|---|
| in `ntdll` (system calls and waits), in all | 49.9 % |
| - waiting for the guards' lock (`watch::guards` from `writes` -> `guard` and `publish`, under `Shadow::update_free`) | 8.6 % |
| - waiting for the refresh threads (`shadow::wide`, `refresh_front`) | 5.4 % |
| - `GetWriteWatch` (`kernel_written` <- `ask_run`) | 5.3 % |
| in NVIDIA's driver: recording our own lists (`prelude`, `card_steps::record`, `card_before`, `send::Own::record`) | 9.9 % |
| `memcpy` (`xmem::soft_read`, `send::take`'s `copy_all`, refresh copies) | 5.8 % |
| the rest, spread thin | about 34 % |

The guards' lock (`watch::guards`), all threads: some 8,000 samples waiting
for it, 5,254 of them the title's own threads in the write-fault handler
(`install::on_write` -> `open`), 1,425 the refresh threads, 922 the
submitting thread, 355 the heap-sync thread. Held while a system call ran
under it: the title's faults opening blocks (`open`, about 580 samples), the
heap-sync thread, the submitting thread and the refresh threads guarding
again (`guard` -> `protect_here`, `cover` -> `protect_alias`, about 470).
`VirtualProtect` under a lock every busy thread needs is the wall here.

`VICTORY_FAULT_UNLOCKED=1` (5c91230, off by default since it is new) opens a
faulting block without the lock, for the same measurement elsewhere (252 of
281 ms in the handler were waits for the lock). Next run: it, against the
same place without it. The other half, guarding again under the lock, has no
switch yet; it is the next code change if the faults' half pays.

## What changed because of it

In `PLAY.cmd` (the RTX 4070 SUPER profile) and the code:

- Card buffers up to 1.5 GB (`VICTORY_CARD_BUFFERS_MB=1536`, VictoryUnified
  2.0.0's value; 1 GB measured as above) and BAR windows up to 1 GB.
- Six list-translation threads (`VICTORY_THIN_THREADS=6`): VictoryUnified
  measured 6 / 8 / 12 / 16 threads at 50.2 / 60.2 / 63.1 / 71.5 ms a frame.
- Frame generation not loaded by default (made ready it holds back 14 % of the
  texture room), the 30 fps cap, DLSS Balanced, shader and pipeline
  pre-compiling before the game starts.
- The driver's background shader work on again (it had been switched off
  here; whether its shaders are slower was never measured).
- The lock-free `has_pending` fast path in `Shadow::nothing_new` and
  `writes_pending` (trustno1-coder/VIctory-NVIDIA 2396eda): every poll took
  `pending`'s lock.
- The ocean's height map read back in its console tiling (trustno1-coder
  a231183, from DoubleGhosty/cool_fox): every log had "a texture copied back
  could not be tiled e=Unsupported".
- mimalloc as the allocator (VictoryUnified: a quarter of the submitting
  thread's samples were in the Windows heap); `victory-heap.exe` is the same
  build without it.
- The ray-tracing-only skinning passes left out while the structure builder is
  off (edsuuu/VI-BR-PORT: 6.8 -> 10.9 fps in a GPU-bound opening).
- Release builds with fat LTO, one codegen unit and x86-64-v3.
- DLSS ultra performance (Series S: 640x360) in the launcher and the F1 menu.

## Tried, or looked at, and left out

- `VICTORY_SEND_CHANGED` (send only the dwords that changed): off since a run
  in which a room lost its indirect light and geometry exploded; the title
  rewrites a value over the same value on purpose. Skipping whole pages that
  look unchanged has the same flaw.
- A faster copy of title memory: it is fast already (`VICTORY_SAFE_COPY`).
- `VICTORY_TEXTURE_LOOK_ONCE`: its own comment says a texture can show older
  bytes; under a millisecond to gain.
- `VICTORY_D3D12_BACKGROUND=0`: see above.
- Other forks' measured no-gains: `VICTORY_ASK_EARLY`, `VICTORY_ASK_EXACT`,
  `VICTORY_FAST_CORES=3`, `VICTORY_WINDOWS_BAR_MB=2048`, PGO, spreading the
  title's threads (`VICTORY_SPREAD`), `VICTORY_CARD_BATCH`.
- Picture costs: half render scale through FSR, `VICTORY_E5_TARGETS`, the
  ray-miss mode, leaving out more ray passes (one gave a magenta cast here).
- VI-BR-PORT's shared guard lock and heap journal (`PORT_GUARD`,
  `PORT_JOURNAL`, 29.4 -> 26.6 ms of preparing there): a rework of the guards'
  locking; ported blind into this tree's version, a missed race is stale data
  or a crash. Worth doing with a profile in hand.
- trustno1-coder's 0174844, 225cba4 and 041d0ee (a shared copy-state lock;
  batched `card.dirty` and a binary-search skip in the landing; `send::take`
  copies in parallel, a lock-free `Card::before`): they go at the same places
  as the table above, but do not apply here as they are. The next ports.

## Next

1. **A profile of the submitting thread on the player's PC.** The tree has a
   sampler (`VICTORY_PROFILE=<from>,<to>,<ms>,<file>`, `victory-loader`'s
   `profile.rs`), and the build ships `victory.pdb`, so the samples' `module+rva`
   frames can be named here with `llvm-symbolizer` against the same build:
   The sampler is compiled into diagnostics builds only:
   `victory-diag.exe play --set VICTORY_WARMUP_RESTART=0 --set VICTORY_PROFILE=120,180,5,%CD%\profile.txt`,
   read against `victory-diag.pdb` of the same build. That says which
   functions inside the 13 ms of refreshes and the 6 ms each of card steps and
   card copies the time goes to.
2. **Port 041d0ee and 0174844 by hand**, against this tree's `send.rs`,
   `shadow.rs` and `host.rs`: the take out of the CPU sides (2.4-2.8 ms) in
   parallel, and fewer locks per refresh. Then 225cba4.
3. **The nothing-new polls** after the fast path: what is left of the 5 ms
   (the `copied` and `ranged` locks, the journal's read lock, `published`).
4. **The write watch**: about 400 askings over 6 GB a frame, 99 % unchanged.
   VictoryUnified measured an asking at 1.5-2 us per MB of range and 6.5 us
   per page it resets; asking fewer and smaller ranges is the lever, and the
   ways tried so far gained nothing, so this one waits for the profile.
5. **Refresh threads**: with six translation threads, try
   `VICTORY_WIDE_THREADS` above its default (3/8 of the threads: 7 here) and
   compare the refreshes' time; not measured yet.

How to test a change: the normal build for frames a second (F3, the same
place each time, after the first start's restart), `victory-diag.exe play`
(the diagnostics build, from a command window in the game folder) for the
copy statistics, and the newest log from `%LOCALAPPDATA%\victory\logs`.

### First run on the merged base (29 Nov 15:57, Series S, DLSS Performance, 1440 out)

Against perf-4070s logs of 29 Nov 01:49 and 28 Nov 23:35, per frame:

| | perf-4070s | vnv-merge, fast set vnv-1 |
|---|---|---|
| submitting thread | 42.0 ms | 48.7 ms |
| of it: asking the write watch | 4.5 | 3.7 |
| planning steps on the card | 5.4 | 2.9 |
| waiting for flights | 1.2 | 0.3 |
| refreshes | 14.4 | 16.9 |
| copies and fills | 1.5 | 3.6 |
| sending the lists | 0.1 | 1.9 |
| submission lock | 0.2 | 1.3 |
| heaps' records and sweep | 0.7 | 2.8 |
| it waited for the card | 1.1 | 4.2 |
| title's threads waited for the card (remaps) | 0 | 5.9 |

Median frame 47 ms (about 21 fps). Only 2 minutes of play straight after a
load (7,400 refresh flushes a frame against 5,500-5,900), and the card's
budget cut from 11.2 to 9.2 GB for the whole run (in earlier runs, for one
frame). Fast set vnv-2: PLACED_READS / PLACED_FILLS out (0.00 a frame),
WAIT_SPIN out (unshown), VICTORY_LAND_BEFORE_REMAP=0 in (the 5.9 ms).
Not yet known: how much of the rest is the base and how much the fast set;
a run with Plain in the same place tells.
