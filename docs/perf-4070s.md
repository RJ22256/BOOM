# perf-4070s: where the frame goes on an RTX 4070 SUPER, and what is next

The `perf-4070s` branch, tuned for one PC: RTX 4070 SUPER (12 GB), Intel
i7-12700KF (8 fast and 4 slow cores, 20 threads), 32 GB of RAM, Windows 11.
This file says what the player's logs of 28-29 November showed, what changed
because of them, what was tried and left out, and what comes next. Numbers are
from those logs unless another source is named; nothing here was measured
twice under the same conditions, so take a difference of a frame or two a
second as noise.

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

## 4070s-4 (29 Nov, after the merged base was measured)

The merged base (vnv-merge) ran slower on this PC: the submitting thread
48.7 ms a frame with its fast set and 51.4 with Plain, against 42.0 here.
It lacks this line's send thread, memory, refresh and pipeline-pieces work
(none of those switches exist there), and its own gains (planning 5.4 ->
2.9 ms) do not make up for it. This line stays the one for frame rate; the
merged one is kept for its ray tracing.

- Fast gains `VICTORY_FAULT_UNLOCKED=1`. The profile of 29 Nov: some 8,000
  samples waited for the guards' lock (the game's threads 5,126 in their
  fault handler, the refresh helpers 1,378, the submitting thread 899, 8.6 %
  of its time), behind the faults' own protection changes.
- A fourth speed choice, Max: Fast plus `VICTORY_COPY_BESIDE=1` and
  `VICTORY_STORE_BESIDE=1` (the game's copies and faulting stores into
  watched memory put in beside the guards: no fault, no protection change,
  no re-guarding; 590 faults a frame in run faults-1). Unmeasured here,
  hence a choice of its own.

## 4070s-5 (29 Nov, evening)

Max (4070s-4) held: no crash in 12 minutes. In light streets the
submitting thread was 31.5 ms a frame (25-30 fps); in a busy one (7,700
draws a frame) 48.4 ms (15-19 fps). Of the busy one: refreshes 12.8 ms
(6,191 "nothing new" polls, 5.27 ms, one after the other on the
submitting thread), copies in the card's memory 9.4 ms (taking the bytes
2.99, recording the list 2.22), planning 6.0, putting title bytes under
flights' writes 5.3, the write watch 4.7; 56 fork-joins waited 3.41 ms.

New in Max:
- `VICTORY_FRONT_FEW=64` (new switch, host.rs; 256 by default): flushes of
  more than 64 copies poll on the kept threads, beside the refreshes.
- `VICTORY_SEND_BESIDE=1` (new switch, host/send.rs and shadow.rs, after
  101Leafy's 059e5c5 in VIctory-NVIDIA): the bytes sent up are copied on
  the kept threads while the list is recorded; joined before the list goes
  to the card, and before the memory is kept or let go.
- `VICTORY_WIDE_SPIN=100` (existing): kept threads and the joining thread
  awake up to 100 us before sleeping.

## 4070s-6: memory in place, tried (29 Nov, late)

The refreshes, copies and copy-backs exist because the card does not read
the title's memory itself. `crate::inplace` (in this tree, off) opens title
memory as a host heap so that it does: `VICTORY_INPLACE=1` for windows of
private memory outside buffers. Never run in this game that we know of.
- Max now carries `VICTORY_INPLACE_PROBE=1` (a probe on 64 MB of our own
  memory at the start; a census of what could go in place at 30 s and
  150 s; nothing of the game's is opened).
- Speed choice 5: Max plus `VICTORY_INPLACE=1`. Stage 2 (title buffers) is
  left out: inplace.rs says not to combine it with `VICTORY_LATE_WAIT`.
