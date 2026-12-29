# Afterglow and Glass Tide on Oriole

The combined prismcache RAM test on the Pixel requested all 960 frames
with no skipped scenes. The audio processor drained the original 16 s
stereo score and the right speaker DSP reported increased excursion.
Physical footage confirms motion through all four scenes. Individual
60 Hz refreshes and audible playback remain unverified. The webcam
returned digital silence. No microphone recording is stored.

The 16 s Afterglow-Pixel6-score-overlay.webm preview combines actual
Pixel footage with the original digital score aligned to the recorded
scenes. Afterglow-Pixel6-screen.webm is silent camera footage of the
display-only run. See AUDIO.md for timing, recovery, and replay.

## Source

Afterglow.t0 is byte-for-byte the demo from adamvy/TURTLES on branch
demo/arm-chatgpt, commit e300037b7c6ddd47b04d6a9d827fd315d726f36a,
blob 48081a04654340b10bde39e327ef5dbad915a82a. display.s and playback.s
adapt the same revision's display and frame lifetime code. The canvas occupies
259,200 bytes in the existing VM gap from offset 0x120000 to 0x15f480.
runFrames restores the two bump pointers after each balanced frame. Use it
only for this audited scene. Retain integers in persistent vectors, never
references created by a frame. No general GC or compiler migration.

The original 120 BPM score in score.t0 has 64 rows, each lasting 15 frames.
The fields are bass, inner note and bell in tenths of a Hz, then drum flags.
Zero means rest. Each act takes sixteen rows. The first call is offset by
75 frames to match the demo. tracker.t0 generates 800 packed stereo S16LE
sample frames at 48 kHz per visual frame. Both channels currently carry the
same mix. The four voices have deterministic phase, so seeking is repeatable.

## Checks on giraffe

Run these sequentially from this directory. The existing CPU scripts reuse
the mode-test fixture directory. None of these commands launch a phone.

    bash cpu-linux.sh sound.t0 tests/sound.t0
    bash cpu-linux.sh tracker.t0 tests/tracker.t0
    bash tests/render.sh
    bash tests/pcm-path.sh
    python3 tests/audio-abi.py
    bash tests/sound-boot.sh

The last two require local licensed files. Keep out/private-aoc and the
afterglow-private workspace private, including ELF, flat and packed outputs.
The private test changes only its isolated copy of the layout. It checks the
actual header and byte equality, with a 32 MiB page offset to clear the
27,745,984-byte image. The 16 MiB production layout and Wi-Fi images stay
unchanged. There is no AoC firmware in the phone benchmark.

tests/render.sh uses a synthetic QEMU output bank for capture. Never package
that fixture for hardware. It emits 960 frames and 768,000 sample frames.
Peak 10,473, RMS 2,037.4. tests/pcm-path.sh verifies every sample through
the driver in a wrapping ring with an artificial consumer at EL1 and EL2.
The EL2 run used 1,862,488 persistent arena bytes and 620,680 heap bytes.
The fixture's control block cannot establish a live peripheral connection.

## Physical checkpoint

The first timed image stopped at its 550,000-byte headroom gate with 528,992
bytes free. Updating the host script during its recovery wait interrupted
its final check. A separate stock verification succeeded (concert-recovery.log).
The second run used an immutable launch copy and the mobile3 heap boundary
at 8 MiB in the same 12 MiB allocation. Its image and source snapshot are
in out/concert-v2. Verify with sha256sum -c evidence/v2.sha256. Use a new
directory and new log names for any subsequent candidate.

The physical USB session returned 63 for the six device-tree flags and
2,626,768 available arena bytes. The flags check AoC, gsa-enabled, the
memory-region and GSA phandle matches, Trusty, and the 48 MiB no-map
reservation. They say nothing about an active service or a calibration.
USB enumeration took 40.971 s. For each frame, the program sampled one
pixel and one packed sample. Cumulative 32-bit sums matched the independent
ARM capture in all 16 groups of 60. Total measured rendering and synthesis
was 8,063,435 us. Slowest group 723,094 us. Peak observed transient frame
cost 320,144 bytes. USB and host waits excluded. These are unpaced numbers.
The panel, amplifiers and wireless device were not driven. August A5 slot B,
vbmeta digest and enforcing verity passed after automatic recovery.
See evidence/concert-v2-boot.log, concert-v2-records.log and concert-match.log.

## Original integration checklist (historical)

The local kernel reference root is ../../work/kernel/private/google-modules.
aoc/aoc_firmware.c and aoc/aoc-interface-gs101.h define the release format.
tests/audio-abi.py checks all 258 method signatures against the 515 entries in
12567016-polygon, following the driver's moving cursor. The local signed-image
bytes and three CS35L41 protection files match the A5 factory vendor partition.
This format check cannot replace GSA signature verification.

1. Establish the supported Trusty client transport. See trusty/drivers/trusty
   trusty.c, trusty-virtio.c and trusty-ipc.c. The version call selects an ABI.
   Its result determines the memory sharing contract. Validate the actual
   device table and IPC device 13 before constructing queues from owned RAM.
2. Use the normal signed AoC lifecycle from aoc/aoc.c and
   soc/gs/drivers/soc/google/gsa/gsa_core.c. The GSA mailbox loads the signed
   image. The start operation uses the Trusty hardware manager service
   com.android.trusty.gsa.hwmgr.aoc. No direct reset fallback. Boot parameters
   need the real board and chip properties and fresh randomness. The unit test
   uses dummy values only. Do not use the AoC no-map reservation for VM scratch.
3. After the ready magic, validate the service directory, control replies
   and output route. sound.t0 uses the copy playback path, not PCM0 mmap.
   The ring writer rejects push rings, malformed state and insufficient space.
   See AUDIO.md for the tested control transport. Digital service binding and drain passed on the Pixel.
4. The Oriole mixer and audio_spk_35l41 library identify separate protection
   firmware and per-unit speaker.cal. Confirm both amps' calibration status
   before any audible trial. No device calibration file was accessed.
5. Connect panel presentation and PCM consumption on a common timeline.
   Check underruns, actual displayed frames and physical audio separately.

## Initial line deltas from mobile

New T0 production 190 lines including 120 sound, 33 tracker, 24 score and
13 graphics and synchronization. The unmodified demo adds 361 T0 lines.
Adapted demo ARM adds 223 lines. Interpreter and compiler delta zero.
Host build adds 3 JavaScript and 3 shell lines. Tests and capture add
124 T0, 141 shell and 80 Python lines. Device C zero. Generated files and
the separate 35-line deferred proposal are excluded.


## Listener replay

Use bash tests/replay.sh --check to check the verified image offline.
With a listener at the phone, bash tests/replay.sh --listen uses the
same temporary build with no camera or microphone. See AUDIO.md for
the measurements and the outstanding listening check.
