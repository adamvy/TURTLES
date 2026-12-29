# Pixel 6 audio transport

Continue from AFTERGLOW.md. Production Wi-Fi and the deferred interpreter
migration remain unchanged. The pieces below are in the isolated Afterglow
tree on giraffe. Everything on the Pixel used a transient RAM image. No
device C, separate allocator, calibration reads, OS install or flash.

## Firmware interface

Reference kernel sources under ../../work/kernel/private/google-modules/trusty
include drivers/trusty/trusty.c, trusty-mem.c, trusty-virtio.c, trusty-ipc.c
and include/linux/trusty/{smcall,sm_err,arm_ffa}.h. Google publishes a
[Trusty reference implementation](https://android.googlesource.com/trusty/lk/trusty/+/a1bb76cca18d6297a2732058999d55ec6ac0ca96/lib/trusty/).
It explains the observed ABI. The exact installed secure firmware revision
has not been identified.

Only fixed driver operations are compiled into the console. Identity-mapped
WB inner-shareable T0 vector storage is live throughout each session. Keep
it outside runFrames. API 5 uses full opaque 64-bit FF-A object handles
in the two ring descriptors and all message entries. Only the FF-A memory
transaction descriptor refers to the dedicated physical pages. Use the
published share and reclaim lifecycle. Never use another service's pages,
or treat the AoC reserved range as available memory.

## Physical measurements

See evidence/audio-*-records.log for raw T0 USB responses and the matching
-boot.log files for preflight, boot and recovered stock state. The response
time in brackets includes USB. The counter inside each record measures only
the requested work.

* probe returned EL2, profile 63, board checks 127, ID 131842, revision 65536,
  2384784 free arena bytes. Trusty API 5, FF-A 1.0, feature probe succeeded,
  normal caller 0. Firmware handshake round trip 11.9 ms.
* box registered and unregistered two zeroed 4 KiB RX/TX message pages in
  388 microseconds. Both operations returned 0. Arena left 2328776 bytes.
* directory returned a 128-byte resource table. The ID 13 IPC record starts
  at byte 20 and has two 32-entry rings. STOP returned -7. The code retained
  the allocations until reset. Reclaim was never issued in that run. The
  zero final result slot was its initializer. The public trusty_virtio.c
  requires ACTIVE at lines 608–614 and smcall.c maps an unhandled bad state
  to internal failure. The old directory-only lifecycle is archived for
  analysis and must not be launched. All three runs recovered August A5,
  slot B, verity enforcing. See evidence/audio-directory.sha256.

## Checks

Run the isolated scripts serially from this directory. They reuse an existing
local build workspace. No phone required for these commands.

    bash tests/client-test.sh
    bash tests/box-test.sh
    bash tests/directory-test.sh
    bash tests/queue-test.sh
    bash tests/queue-build.sh >evidence/queue-build.log 2>&1

Use fresh output and log names to preserve a physical snapshot. The simulator
tests include invalid geometry, an interrupted descriptor lookup, full-width
handle use, all 32 RX entries, a malformed notification and reverse-order
teardown. A resource table alone says nothing about audible playback.

## Queue and service results

* queue received the 24-byte
  GO_ONLINE packet, including addresses 53, type 1, no body. The directory,
  two 8 KiB rings and 32 fresh 4 KiB message buffers used the published ABI.
  The complete session including STOP, reclaim and UNMAP took 2648 us,
  leaving 2122656 arena bytes. The active STOP returned zero.
* state reached the dedicated AoC manager and received a reply. T0
  initially expected the negotiated address in the source field. Reference
  tipc_virtio_dev.c handle_tx_msg uses source zero and the local channel as
  destination. This run left the response uninterpreted. Cleanup succeeded.
* status used that zero sender, the unique local channel 1024, fixed response
  size, response opcode and zero error. The Pixel confirmed state 0, inactive
  and held in reset, from GSA_AOC_GET_STATE on com.android.trusty.gsa.hwmgr.aoc.
  The manager request and the disconnect completed. The final -15 is the
  documented SM_ERR_NOP_DONE result. All 35 queue and message objects and
  the directory were reclaimed. Both message pages were unregistered.
  Full device time 6901 us. USB round trip 15.3 ms. 2095848 arena bytes left.
  These three sessions recovered August A5 slot B. Check the logs with
  python3 tests/audio-proof.py and sha256sum -c evidence/audio-status.sha256.
  No playback, firmware authentication or panel presentation occurred.

The control exchange follows trusty-ipc.c and trusty-virtio.c, then
soc/gs/drivers/soc/google/gsa/gsa_core.c and hwmgr-ipc.h. Compare
soc/gs/include/linux/gsa/gsa_aoc.h for the state enumeration. The normal
signed image loader is different from the Trusty status service. On this
model it requires a coherent header page, the image body in the designated
AoC region, GSA mailbox authentication and matching boot parameters.
The kernel raviole config has GSA=m and neither pKVM S2MPU dependency set.
There is no matching reason to send a pKVM wake command or edit policies.

Additional production lines this iteration are 222 T0 and 235 ARM, including
the fixed call bindings. The driver T0 subtotal consists of board 27,
query 17, pages 23, directory 36, queues 66 and status 53. ARM bindings
are 34, 52 and 149 respectively. No interpreter, compiler or C edits.
Additional isolated fixtures and host checks are 182 T0, 349 ARM, 136 shell
plus the log validator. Prior render and tracker counts remain in AFTERGLOW.md.

## Measured GS101 inputs and private offline image staging

The seventh transient boot identified the exact live chipid range and no
GSA translation overrides from the checked bindings. It read product and
revision fields only (gs-chipid.c variant GS101). Type 1, revision 0x11,
product 0x09845000. The force-vnom, GNSS, Wi-Fi and prevent-load options
were zero or their documented zero defaults. 2219040 arena bytes remained.
The local profile cannot establish a successful load. Stock recovery passed.

    bash tests/state-test.sh
    bash tests/status-build.sh >evidence/status-build.log 2>&1
    bash tests/options-build.sh >evidence/options-build.log 2>&1
    bash tests/firmware-stage.sh
    python3 tests/audio-proof.py

The last ARM fixture is private and CPU-only. Its destination is synthetic
test RAM, never a device address to use on the phone. The complete body
of 15154880 bytes matched at EL1 and EL2 including a separate guard check
on each side. Actual arena use was 396408 and 395264 bytes respectively,
heap 201320 bytes. The fixture passes a dummy seed. A physical load requires
a fresh seed, the exact validated device-owned memory region, the coherent
header contract, GSA authentication and only then the boot parameters and
start command. No change to the reserved memory or amplifier occurred.
The source archive for each physical status experiment remains in out.

The options and private staging step adds 48 production T0 lines and
24 fixture T0 plus 27 shell lines. Combined with the previous transport
step this is +270 device T0, +235 ARM, +206 fixture T0, +349 fixture ARM,
+163 shell and the 30-line Python validator. Excludes generated files.

## Signed image preflight on the Pixel

The private test verifies the local August vendor image against the licensed
firmware input. Keep all ELF, flat and boot images containing these bytes local.
The isolated console uses a 32 MiB event page offset. The 27745984-byte flat
image includes the original 15158976-byte signed asset at offset 12587008.
The signed header declares a 20 MiB extent starting at the live audio
phandle's address, within a dedicated 48 MiB no-map region. This region
is excluded from the allocator. The driver must reject overlapping ranges.

Four RAM boots on the physical Oriole returned to stock August B with
verity enforcing. Check evidence/private-header.sha256 for the four
image hashes and eight USB and recovery logs. Only the first four rows
below were measured on the phone. Times refer to the T0 counter.

| Run | Manager status µs | Observation |
| --- | ---: | --- |
| ready | 6794 | Gate 2 stopped before reading the mailbox. USB had consumed the page claim. |
| layout | 6778 | Gate 5 verified the active USB event buffer. No pending mailbox traffic. |
| demand | 6780 | Request and acknowledgement already high. Neither asserted nor released by T0. |
| header | 6799 | All 1024 words copied to a dedicated noncacheable XN header page and read back in 2827 µs. 1857656 arena bytes free. |

No load, firmware start or playback occurred on the phone. The old
T0 image and real stock slots are unchanged. The credential file and
per-unit speaker data were never needed for these checks.

## Offline continuation

Run in the isolated Afterglow tree on giraffe. The private check requires
the original licensed files. CHECK_ONLY exits before stock device preflight.

    python3 tests/private-proof.py
    sha256sum -c evidence/private-header.sha256
    CHECK_ONLY=1 python3 tests/private-audio.py
    bash tests/cycle-test.sh
    bash cpu-linux.sh sound.t0 sound-control.t0 tests/sound.t0 tests/control.t0
    bash tests/pcm-path.sh

The private packed CPU check compares all 4096 header bytes, verifies
the attributes of the dedicated page and checks that copyWords compiles
before the driver would stage the body. EL1 and EL2 used 2463592 and
2464528 arena bytes versus 2391880 and 2393792 before the compile check.
The simulated manager confirms load, unload and return to inactive status.
On physical hardware the normal GSA service must authenticate the image.
Only after its success can a distinct boot step supply fresh entropy and
the parameters at the IPC offset and request startup. A timeout or a
rejected load stops the attempt. The load test never requests startup.

Google references under private/google-modules include aoc/aoc.c,
aoc/aoc_v1.c, aoc_ipc/aoc_ipc_core.c, aoc/aoc_service_core.c,
aoc/aoc-interface-gs101.h and aoc/alsa/aoc_alsa_hw.c.
sound-control.t0 binds audio_output_control and audio_playback1 in one
directory. Both queues and the PCM ring must fit and be disjoint. Down
queue submissions signal the service interrupt. Draining a previously full
up queue signals it again. Ordinary non-push PCM writes need no doorbell.
The request waits at most 50 intervals of 10 ms on a live transport.
The test substitutes a counting wait and a simulated peer. Matching the
command, sequence, length and zero reply is a conservative acceptance
condition pending real response evidence.

The packed CPU run in evidence/pcm-bell.log exercised endpoint setup,
start, all 960 frames and 768000 stereo sample frames, and stop. EL1 and
EL2 used 1899464 and 1897600 arena bytes and 645192 heap bytes each.
Wall time for the combined host job was 27.771 s. This is neither a
speaker measurement nor a display refresh measurement. The synthetic
peer models no physical latency or routing. See evidence/control-bell.log
for busy, timeout, full, counter wrap, malformed and rejected reply cases.

## Source counts

Net lines against the untouched mobile checkout, excluding generated
outputs and documentation. Count newlines in tracked source locations
at the top level, tests and src/arm. The deferred design adds 35 doc lines.

| Segment | This iteration | Since mobile |
| --- | ---: | ---: |
| Sound and driver T0 | +239 | +629 |
| Tracker, score, graphics and synchronization T0 | 0 | +70 |
| Original Afterglow T0 | 0 | +361 |
| Transport ARM | 0 | +235 |
| Drawing and playback ARM | 0 | +223 |
| Interpreter, compiler and device C | 0 | 0 |
| Host JS and shell | 0 | +3 and +3 |
| Fixture T0 and ARM | +131 and 0 | +461 and +349 |
| Fixture shell and Python | +11 and +122 | +315 and +232 |

## Physical digital playback checkpoint

The board provides a dedicated 48 MiB audio reservation for signed firmware
and playback interface. The firmware image remains private. The header was
submitted from a separate coherent T0 page. After the GSA submission the
driver never reads the image body. Only the IPC area after the 20 MiB signed
extent and before the dedicated capture, playback and sensor heaps is used.
No protection policy, storage or calibration was changed. The normal GSA
state commands worked with the inherited routing. No SSMT changes were made.

On the physical Pixel, private-verify returned a 9221836 µs elapsed time
but the connection failed before the next status record. Its GSA outcome
is unknown. That gap exceeded the two-second limit in timerGuard. The
revised staging code runs the existing guard between 29 checked copy
segments and includes a result in the initial reply. The private-paced run
confirmed the transitions INACTIVE, LOADED, INACTIVE. The first physical
start reached RUNNING and bound both queues in 290076 µs. A fresh random
word enters in the USB start packet. The host never prints or stores it.

The matching reference paths in private/google-modules include
soc/gs/include/linux/gsa/gsa_aoc.h, aoc/mailbox-wc.c, aoc/aoc.c,
aoc/alsa/aoc_alsa_hw.c and aoc/alsa/aoc_alsa_pcm.c. The Oriole mixer path
low-latency-playbackP selects TDM_0_RX Mixer EP2, or source 1 to sink 0.
The initial strict echo expectation rejected the actual response. The
28-byte reply carried sequence 4 and ID 288 for request 0 and ID 206.
The single outstanding request path now requires empty queues before
sending, verified consumption of the submitted request, a single response,
full packet and command lengths, correct type and zero status. The
standalone parser retains its strict echo test. No mismatched message
can authorize a different hardware command.

| Physical run | Observation |
| --- | --- |
| silence | Preparing an empty 4096-frame ring advanced both counters to 16384. This alone cannot prove playback. |
| score | Without a sink binding, the first four score blocks stalled. T0 stopped after 500662 µs and the read counter advanced only during teardown. |
| bind | BIND2 to speaker TDM0, start, complete drain, stop, unbind, shutdown and unload. Both counters ended at 3088384. |

The bound run generated and delivered 3072000 bytes of original music to
the real AoC, or 768000 stereo frames. The player reached the drained
state before source-off. The scene advanced from actual consumer progress,
with up to four 800-frame blocks queued. 960 frames were drawn into T0
memory in 16011967 µs, 59.955 rendered frames/s, with zero skips. The
sampled visual checksum 3575033610 matches the prior unpaced render.
Peak transient arena use was 333328 bytes and 1410864 bytes remained
at the services query. Firmware copy and verification took 9205063 µs,
authentication 30046 µs. Stock August B was verified after the run.
No panel refresh or acoustic output has been established by this evidence.

Keep out/private-bind intact. RAM boot image SHA256
e27e6abe147a0ffa14e839884ec31c37738da59cf7219b651e37093d7a986fb0.
Review the USB transcripts and local hashes with the following commands.

    python3 tests/boot-audio-proof.py
    sha256sum -c evidence/private-bind.sha256
    cat evidence/private-bind-records.log

For the offline sample-clock test, run bash tests/clock.sh with the
reference render present. The EL1 and EL2 consumer alternates 272 and 528
sample frames, crosses a 32-bit byte-counter wrap and compares the entire
render and PCM against the saved SHA256 values. See evidence/clock-final.log.
T0_GLOW=1 bash cpu-linux.sh sound.t0 tracker.t0 score.t0 graphics.t0 Afterglow.t0 concert.t0 sound-clock.t0 tests/clock-stop.t0 checks stall, underrun,
corrupt counters and presentation failure. The final packaged CPU run
also exercised the real driver-facing T0 player with a simulated peer
and verified all 960 frames and the reference checksum.

### Source delta through private-bind

| Segment | Since private-header and control | Since mobile |
| --- | ---: | ---: |
| Native audio and driver T0 | +209 | +838 |
| Tracker, score, graphics, concert T0 | 0 | +70 |
| Unchanged scene T0 | 0 | +361 |
| ARM transport and display | 0 | +235 and +223 |
| Interpreter, compiler and device C | 0 | 0 |
| Host JS and shell | 0 | +3 and +3 |
| Tests T0 and ARM | +153 and 0 | +614 and +349 |
| Tests shell and Python | +37 and +67 | +352 and +299 |

The display and amplifier tasks remain separate physical checks. The two
SPI chips use different tuning files. Stock assets and firmware formats
have been identified. Neither amplifier has been enabled by this test.
No phone camera evidence is claimed for a digital-only run.

## Physical speaker startup on August Oriole

The isolated amp console uses the same memory, USB and boot preflight as
the verified digital player. These tests do not require an Android rebuild.
They run from RAM, reset the speaker chips and check the exact stock slot,
vbmeta, baseband and verity after the watchdog reboot. No SPI or per-unit
data is sent to the host apart from public status, identity and timings.

* The live tree matched both chip selects, both resets, two enabled B2
  devices on the 25 MHz-capable bus and a common supply. The two controller
  masks are 127. The initial pin report is all zero. The last two DT flags
  are both zero. Neither simple-framebuffer nor a framebuffer reservation
  proves active scanout in this handoff.
* Stage amp checked wiring. Stage id exercised a view-lifetime failure
  before chip selection. Stage id2 uses matching fixed views across
  requests. Both CS35L41s reported boot done, boot error clear, device
  0x35a40 and revision 0xb2 in 8923 and 8922 us. The original pin state
  was restored. Recheck with sha256sum -c evidence/private-id2.sha256.
* Stage trim follows the normal manufacturer B2 errata and OTP unpack
  steps. OTP is never written. The chip's factory data is read twice,
  applied to volatile working registers and checked field by field.
  Tests use artificial data. The two layout variants differ at field 93.
  Each physical chip passed in sequence in 125347 and 128200 us including
  identification and reset. The console had 2082120 arena bytes left.
  Recheck with sha256sum -c evidence/private-trim.sha256.
* Reference sources in the matched kernel checkout are gs101-raviole-audio.dtsi,
  gs101-usi.dtsi, pinctrl-gs.c, regmap-spi.c, cs35l41-spi.c, cs35l41.c
  (probe, dsp_init, otp_unpack), cs35l41-tables.c, and snd_soc_wm_adsp
  (wm_halo_region_to_reg, wm_halo_setup_algs, wm_adsp_load_coeff).
  GPP25 pins 0..3 are CLK, MOSI, MISO and left select. GPP1-0 is right
  select. GPP16-3 and GPP23-7 are the resets. T0 clocks mode 0 using
  these assigned GPIOs only. Both selects idle high. The amp remains off.

### Verified CS35L41 protection firmware preload and start

Stage halo stopped at word zero on both chips. Single-word transfers
were incorrect for packed X memory. Stage burst keeps select asserted for
the complete packed region, in the same order as regmap_raw_write_async.
It compares every word with SPI readback before moving on. On actual
hardware the left and right channels verified 8,262 and 8,256 words in
2,638,195 and 2,636,772 us. The counts include both tuning blocks. The
packed firmware directory was also verified through its unpacked 24-bit
view. All three input hashes are pinned to stock A5. tests/halo-pack.py
writes the original opaque files only into a private output directory.
The descriptors refer to bytes in the image. No firmware is copied into
the lexical arena.

Stage dsp performed the matched speaker-local wm_halo_ops lock_memory
and start_core lifecycle. It observed HALO_STATE change from 0 to 2,
CSPL_STATE 0, mailbox 0 and core enable 1 on both chips. The individual
times were 2,654,618 and 2,649,908 us. The original GPIO state and
stock Android were recovered. Run python3 tests/amp-proof.py to check
the archived id2, trim, burst and dsp reports, software and images.

A separate stage calstatus verifies the ordinary RESUME and PAUSE path.
In the local A5 audio_spk_35l41.so status diagnostics, the branches at
0x993c and 0x995c map 2 to calibration applied, 1 to defaults and any
other value to invalid. The left mailbox confirmed PAUSE but calibration
status stayed zero through the bounded poll and the selected resistance
was absent. The second USB IN request timed out after 20 seconds. No
result for the right chip in this run. The watchdog recovered stock.
The amp factory trims and the external speaker data have distinct roles.
An initialized DSP alone does not prove calibrated protection.

### Joining the digital stream and the codec

The TDM candidate uses the existing 32 MiB image layout. The AoC asset
is unchanged at offset 12587008, length 15158976. The two DSPs use the
separate 41692-byte view at offset 27745984. The flat image ends at byte
27787676, before the USB event page. The hardware-bound T0 entry uses
a silent block in place of the concert for these clock checks. The CPU
test still runs the 960-frame concert and separately checks the receive
setup on a test register bank. The probe returns only status, never
per-speaker calibration values. Old physical results remain versioned
in out/private-*/ and evidence/private-*-records.log.

The first combined test, private-tdm, confirmed source 1 running, with
PCM producer and consumer advancing from 16384 to 32768 bytes. Both
sampled PLL_LOCK bits stayed clear and the right CSPL status was 1,
an error. No amplifier output was enabled. AoC halt, unload, inactive,
reclaim and the August slot B boot passed. See private-tdm.sha256.

Stage monitor added the stock right-channel slots and DSP monitor routes,
then stopped before source-on because the local AMP bit was high at reset.
Stage route recorded this bit as 1, cleared it with GLOBAL_EN still zero,
set digital mute, verified the DSP input and sensor routes and ran the
silent stream. The PCM counters advanced 16384 bytes again. No PLL lock
was observed. HALO reached 2 and CSPL indicated error 1. This includes
no amplifier activation. Both runs returned to the approved Android build.

### Reproduction and source counts through the timing diagnostic

tests/join.py composes isolated copies from the immutable digital build
recipe and the speaker sources. Each build requires a fresh phase name.
The assembler outputs go to a 0700 private temporary directory. Retained
RAM images and compact inputs are private sparse copies checked byte for
byte. A build rechecks the production firmware files and the stock device
preflight. A physical launch is separate. The ARM tests and build must
pass before any launch. Use a unique evidence/private-PHASE-build.log
for each build as the package check requires the four ARM traces there.
Do not publish vendor-containing boot images, blobs or local build trees.

| Segment | Added since bind | Added since mobile |
| --- | ---: | ---: |
| Audio T0, including diagnostics | 342 | 1180 |
| Tracker, score, graphics, concert T0 | 0 | 70 |
| Unchanged Afterglow scene T0 | 0 | 361 |
| Transport ARM | 0 | 235 |
| Rendering and playback ARM | 0 | 223 |
| Runtime, compiler, device C | 0 | 0 |
| Host JavaScript and shell | 0 | 3 and 3 |
| Tests T0, Python | 121 and 250 | 735 and 549 |
| Tests shell, ARM | 33 and 0 | 385 and 349 |

Counts include blanks and comments in project sources. Generated layout
tables, build trees, copied snapshots, binaries and prose are excluded.
The migration design remains in src/arm/SELF_HOSTING.md.

### Muted timing result on the physical Pixel

The timing image is 73ce394df3fe44c681e4ad79de42517929fcf1a78613f403a205570a95a95586.
The driver samples exactly the five clocks/formats and four raw status
registers in cs35l41_dump_debug_info. Recheck the signed RAM image, tested
code and logs with sha256sum -c evidence/private-timing.sha256.

| Field | Result |
| --- | --- |
| PLL clock, DSP clock, serial rate | 0x510, 3, 0x28 |
| Serial format, RX word length | 0x20180000, 24 |
| Raw IRQ status 1..4 | 0x40806000, 0x0a000000, 0x20000010, 0x82000002 |
| HALO_STATE on first and last samples | 1 then 2 |
| CSPL_STATE on first and last samples | 0 then 1 (error) |
| Source and consumer | Both 16384 to 32768, 4096 silent stereo frames |
| Right protection words verified | 8256 |
| Codec interval | 2759456 us |
| Remaining arena on .chip | 998152 bytes |

Both PLL_LOCK samples were zero. RAW_STATUS3 bit 4 is PLL_UNLOCK.
The DSP reported an error before the resume path. Do not interpret
chipState[5] as a valid resistance reading here. Until checkProtection
is reached it is still the CORE_EN register. The power stage was kept
off. The result does not establish physical BCLK absence. Do not replay
this run unchanged. AoC halt, unload and resource return passed. Android
stock A5 slot B with verity enforcing recovered at 03:42:40 UTC.

The next issue is ordering of power, DSP start and PCM source trigger.
Check cs35l41_main_amp_event and cs35l41_set_cspl_mbox_cmd in the matched
source, and compare Linux cs35l41-lib.c around line 1198. The upstream
note about waiting for PLL lock before PCM trigger is for shared boosts.
Oriole uses separate internal boosts. Do not assume shared-boost setup.
Verify the chip can be clocked in muted operation and confirm the normal
calibration path before enabling an output. Preserve the existing mute,
temperature, short-circuit and boost protections. No user storage was read.
No physical panel or acoustic result is claimed.

### Confirming the physical reference clock

The two speaker channels have independent internal boost components.
The T0 driver now checks the 1000 nH, 30 uF, 3500 mA and high impedance
properties in the live FDT. It follows cs35l41_boost_config and the
CS35L41 power-up and power-down patches. The output stage and converter
remain off. The driver checks digital mute and temperature, overcurrent
and boost faults. See tests/quiet.t0 for the modeled success, missing
acknowledgement, missing clock and fault cases.

| RAM run | Right chip result | Interval in us | Free bytes on .chip |
| --- | --- | ---: | ---: |
| quiet | Global power-up done. Both latched and live PLL_LOCK were 2. Power-down done. | 2697639 | 999696 |
| locked | Both locks 2. HALO 2, CSPL 1. The protection check stopped before RESUME. | 2760958 | 971016 |
| order | Protection failed even before clocking PCM. CSPL_ERRORNO 15. | 2747745 | 972840 |

The order test places DSP start and RESUME ahead of global power,
following cs35l41_dsp_load_ev and cs35l41_main_amp_event. The DSP was
already in error, so RESUME, global enable and the PCM source never
ran. The final return code 37 is a PAUSE timeout during cleanup. The
before and after fields were identical. In order, CSPL_STATE 1,
CSPL_ERRORNO 15, CSPL_ENABLE 1, CAL_STATUS 0, CAL_SET_STATUS 0,
HALO_HEARTBEAT 1, GLOBAL_SAMPLE_RATE_HW 0 and FIRMWARE_STATE 0.
The addresses are checked against the matched WMFW control directory.
Zero calibration status alone does not establish the meaning of 15.
Both clocked runs shut down normally and the third stopped the DSP
and reset both chips. All three completed the AoC shutdown, reclaim
and verified August slot B boot. Recheck each private-<phase>.sha256
from the project root. These are already completed one-shot trials.

From timing to order, driver T0 grew 72 lines, tests 34 T0 and 2
Python lines. No added ARM or C in the sound driver at this step.

### Presenter and panel

The offline presenter enlarges 180 by 360 to 720 by 1440 in the
center of a 1080-pixel row. The inputs use the existing canvas and
a checked 777600-element pair vector. tests/present.sh verifies every
pixel, both 180-pixel margins and adjacent guards at EL1 and EL2.
The presenter adds 44 ARM lines. panel.t0 adds 9 T0 lines.
The private-panel build expected the first four aligned 2 MiB blocks
of the display reservation to be noncacheable and execute-never.
The first offline check erroneously expected write-back. The corrected
check verifies the independent full descriptor value 0x600000fac00709
and subsequent 2 MiB steps, plus all surrounding descriptors.

The physical preflight returned panel unavailable after 31.8 ms, before
writing pixels or loading audio. It did not isolate which condition
failed. The camera job did not record a frame. Recovery verified. No
display trigger changes were made. Automatic review rejected a proposed
build that would have changed the inherited display trigger. Do not
retry the change or bypass the rejection. There is no on-panel result.

### Independent stereo readback and global sample rate

The dual test compares the two packed firmware and tuning uploads with
a host-side model of the unpacked Y memory, including the final three
per-channel words. A 32-bit rolling checksum over 2044 words per chip
matched across views. All 16518 source words passed the original SPI
comparisons as well. Both chips reported running with CSPL_ERRORNO 0
and GLOBAL_SAMPLE_RATE_HW 48000, and both acknowledged PAUSE. Neither
speaker was powered. The checks took 5929069 us. Arena left 1047080 B.

The earlier TDM setup used the wrong rate table. In the matched
cs35l41.c, cs35l41_pll_sysclk at line 82 maps 48000 to 9. That table
selects a PLL reference frequency. The driver instead programs the
global rate from cs35l41_fs_rates at lines 2688 to 2702. There 9 selects
11025 Hz and 3 selects 48000 Hz. The 6144000 Hz reference still needs
PLL index 0x28. The two selectors now have separate regression checks.

The checks are in tests/clock-proof.py. They validate archived logs,
source snapshots, compiled images and recovery without starting a device.
The storage check for the tmpfs-based builds reserves 50 GiB on disk
plus 256 MiB of working space before staging. The three in-container
images total 80 MiB and the preserved sparse pair uses about 12 MiB per
milestone. This workstation is close to its reserve.

The private-rate image was the corrective run. Both clock lock bits
read 2, CSPL_STATE and CSPL_ERRORNO stayed zero, and the firmware
reported 48000 Hz both times. Heartbeat advanced from 2 to 42. The
firmware reported default calibration (1) and a selected resistance,
not a per-unit calibration. No per-unit data were read or emitted.
The channel stayed digitally muted with the output and boost off.
4096 silent frames drained. Right channel preparation and check
took 2731400 us and left 966072 bytes at the chip report. Verified
stock recovery at 04:12:17 UTC. See evidence/private-rate.sha256.

### First gated right channel performance

The private-listen image used the normal right speaker path with hard
mute and digital mute, protection loaded, the product's 1.90 A converter
limit and gain setting 17. The first attempt used a two-second window at
minus 36 dB. It required live PLL, CSPL, rate, thermal, converter and
resistance checks. The opening and closing readbacks passed on frame
20 and 140 respectively. All 960 canvas frames and 768000 stereo samples
completed in 16015411 us without skips. Arena remaining 1035152 B and
peak reported per-iteration arena delta 333568 B. HALO heartbeat reached
24052. CAL_SET_STATUS stayed at 1 and CSPL stayed healthy. The protection
firmware's SPK_OUTPUT_POWER word did not return a nonzero reading during
or outside this interval. No microphone or display was used. Electrical
and acoustic output remain unconfirmed. The boot verified stock recovery.

### Physical sink check

The private-meter RAM boot issued only three read-only mixer queries
between source start and stop. See aoc-interface-gs101.h commands 245,
234 and 211, aoc_alsa_hw.c aoc_audio_volume_set and aoc_alsa_card.c
line 1874. Reply data gave speaker bitmap 2, processing mode 1 (active),
and speaker block 16 component 0 key 1 volume 1000, matching the default.
No mixer setting was changed. The transaction took 51032 us including
silent source start, stop and unbind. Free arena 1016192 B. No amplifier
or display operation. Stock A5 slot B recovery verified at 04:21:41 UTC.

The earlier two-second test excerpt had a source peak of -10.90 dBFS
and RMS -24.22 dBFS, before the additional 36 dB of attenuation. The
matched Google audio_spk_35l41.so ConvertRawToPower method scales the
unsigned word by 2^-23 and applies 5 log10(raw * 667.1889 / 1e-6)
after that conversion. The smallest positive raw value corresponds to
9.5 on this log scale. A zero report does not establish acoustic silence.
Do not use an increase in gain as a substitute for acoustic evidence.
No microphone recording was made. The digital and physical milestones
remain distinct.

### Source ledger at private-meter

Physical lines include blanks and comments. Relative to the previous
private-timing checkpoint and the preserved mobile Wi-Fi tree. The
scene is a copy of Adam's unmodified Afterglow. Private vendor payloads,
generated layouts, temporary files and snapshots are excluded.

| Source group | Since timing | Since mobile |
| --- | ---: | ---: |
| Audio T0 including diagnostics | +152 | +1332 |
| Tracker, score, concert, graphics T0 | 0 | +70 |
| Panel binding T0 | +9 | +9 |
| Existing scene T0 | 0 | +361 |
| Audio transport ARM | 0 | +235 |
| Rendering and playback ARM | +44 | +267 |
| Interpreter, compiler, device C | 0 | 0 |
| Host JavaScript and shell | 0 | +3 and +3 |
| Tests T0, Python | +116 and +140 | +851 and +689 |
| Tests shell, ARM | +23 and 0 | +408 and +349 |

The deferred 35-line migration note is separate. Run python3
tests/clock-proof.py here to replay all eight evidence checks without
the phone. Tests include their own source snapshots. The current
tests/join.py selects the most recent meter test, not playback. The
exact right-channel driver and recipe are in out/private-listen/tests.
The Wi-Fi checkout and the private-bind evidence are unchanged.

### Integrated CPU regression after private-meter

Run bash tests/avsync.sh from this checkout with the existing TCG test
container. It renders the original tracker, scene and 4x presenter on
the same clock with a simulated codec and a RAM destination. It uses
neither the panel nor the audio processor. The controller and its trigger
are absent. The simulated protection and power responses are test data.

The consumer alternately reads 272 and 528 frames at a time across the
32-bit counter wrap. The test checks the gate on every frame, verifies
the original scene and PCM digests and compares the final enlarged image,
margins and adjacent guards. It also injects thermal, short, clock, enable,
state, error, rate, calibration, resistance and drawing failures during
the open interval. A missing closing frame must still leave both mutes
set on the next frame. The drawing failure initially left the gate open
until cleanup. The callback now mutes immediately on that path. See
evidence/avsync-draw-failed.log for the earlier failure.

EL1 and EL2 passed, each with 960 frames, 768000 stereo sample frames,
zero skips, peak transient arena delta 335936 B and heap 1534296 B.
The reported arena values were 3600712 B and 3598000 B respectively.
These are CPU harness results. The one-line change has not run on the
physical phone. All eight previous physical records and the earlier
private-bind hashes were rechecked separately.

Run python3 -B tests/score-match.py for the independent score comparison.
It uses only the existing T0 render, with synthetic noise and filtering.
The filtered 421 ms onset scored 0.948 at 420 ms, on a 20 ms grid. The
largest negative control was 0.348. The 1 ms difference in this case
is not a timing accuracy claim. No microphone, recording or physical
acoustic measurement was involved.

Source delta from private-meter is one replaced T0 line, zero net device
lines, plus 44 test T0, 62 test Python and 27 test shell lines. The
cumulative differences from mobile are 1772 device T0, 502 ARM, zero
device C, three host JavaScript and three host shell lines. Tests total
895 T0, 751 Python, 435 shell and 349 assembly lines above mobile.
Generated intermediates and evidence remain separate.

### First-to-last-note test, private-whole

The earlier two-second gate missed the introduction. cue.t0 primes the
4096-frame PCM ring with three 800-frame silent blocks followed by the
first 800 score frames. The playhead measures the music from the end of
the silence. A late gate, reversed, stalled or empty consumer, a failed
draw or a failed health check ends playback muted. The speaker's standard
protection firmware, gain 17, 1.90 A limit and minus 36 dB trim are unchanged.

Run python3 tests/cue.py for the independent ARM simulation. Fault cases
run in separate bounded frames. EL1 and EL2 passed with exactly 9600 zero
bytes followed by the same 3072000 music bytes, all 960 canvas frames,
scaled final frame and guards. Arena deltas peaked at 336424 B. See
evidence/cue.log and evidence/cue.sha256. The host recipe now includes
the level query test only for the mixer-query image. The earlier build
with an unresolved test-only word never went to the device.

The physical Pixel RAM test opened the right channel at consumer frame
960 of the 2400 silent frames. This left 30 ms until the first note. Both
mutes were reapplied at music frame 768000. Counters finished at 3097984
bytes each including 16384 setup bytes. The canvas checksum was 3575033610
over 960 frames with zero skips. The clock measured 16048762 us including
the lead-in. This is a software consumer clock, not a display measurement.
Peak temporary arena delta was 335688 B with 956200 B left on .chip.
The console .start round trip took 28404.0 ms including firmware startup.
Protection was running at 48000 Hz with no error. The output-power word
returned no positive value. Physical audibility remains unverified.

Evidence lives in evidence/private-whole-{build,boot,records}.log and
evidence/private-whole.sha256. The RAM image, driver and build script
snapshots stay private. Stock A5 slot B with enforcing verity recovered
at 04:38:20 UTC. Run python3 -B tests/clock-proof.py to check all nine
records through this point offline. The earlier image and Wi-Fi tree
remain separate.

Since the preceding offline regression the project added 46 device T0,
26 test T0 and 46 test Python lines. Totals above mobile at private-whole
are 1818 device T0, 502 ARM, 0 C, 3 host JavaScript and 3 host shell
lines. Tests add 921 T0, 797 Python, 435 shell and 349 assembly. Counts
exclude generated products, private data, evidence and documentation.

### Protection logger check, private-travel

The previous 16 s interval had no positive power samples. To collect
independent evidence, tests/halo-pack.py checks the exact shipping
firmware control descriptors against their names, algorithm, lengths,
offsets and flags. Algorithm 0xcd starts at XM word 148. The five words
at offsets 67 through 71 are four-byte readable, volatile ALSA controls.
The matching snd_soc_wm_adsp/wmfw.h defines the flag bits. In wm_adsp.c
wm_coeff_read_ctrl reads volatile words directly while enabled and
running. No control in this group is written, acknowledged or reset.
The packed XM data in the original firmware has zero in all five locations.

The extra check is scheduled before opening and every 15 scenes. The
four-bit mask is local to T0. From low to high it reports a nonzero
over-temperature count, over-excursion count, abnormal mute or low VMON
flag. Each path and a bad all-ones peak were tested at EL1 and EL2.
The .faults record for this build contains raw starting and latest max
excursion, that mask, then a count of increases. No units are assumed.

On the actual Pixel, .faults returned 5974/5974/8/0. Code -12 at 18146 us
stopped in silence before unmute or drawing. The first 12800 queued bytes
drained and counters both finished at 29184 bytes including setup. The
right chip reported 48000 Hz, error zero, heartbeat 76. Free arena on
.chip was 954424 B. Console start took 12340.4 ms and the stream 2758889 us.
The matching driver routes VMON and IMON to DSP RX3 and RX4. No evidence
establishes whether this particular logger flag is expected under hard
mute, persists, or represents a fault. It does not establish low battery,
speaker failure, audible output, or silence during the earlier score.
Leave both mutes in place until that question can be resolved. Do not
clear the logger, increase gain, or repeat the unguarded score to test it.
The useful next control is a comparison of the logger before and after
DSP resume with the amplifier still off and no PCM source running.

Stock A5 slot B with enforcing verity recovered at 04:43:39 UTC. See
evidence/private-travel-{build,boot,records}.log and the adjacent checksum
manifest. python3 -B tests/clock-proof.py checks all ten physical records.
The build entry point python3 tests/join.py travel is separate from
launch. It needs a fresh output location and an exact connected stock
preflight. The existing output directory prevents overwriting evidence.

Relative to private-whole this adds 12 device T0 lines and 10 T0 plus
16 Python test lines. The cumulative source delta from mobile is 1830
device T0 (1390 audio and diagnostics, 70 music and graphics helpers,
361 original scene, 9 display binding), 502 assembly (235 audio transport,
267 rendering and playback), 0 device C, 3 host JavaScript and 3 host
shell lines. Tests add 931 T0, 813 Python, 435 shell and 349 assembly.
No interpreter, compiler or Wi-Fi tree changes. Generated build scripts,
binary assets and documentation are outside the counts.

### Isolated logger with no amplifier output or PCM, private-standby

This diagnostic keeps both mutes set and verifies the converter, main
amplifier and global output remain off. The physical package excludes
the powerMuted word. The mock power-up exercise still uses it. The
intermediate private-standby-unlaunched build was never sent.

The Pixel reported zero raw maximum excursion and zero VMON low flag at
all five checkpoints. Those were after DSP startup, after RESUME and
following three successive 10 ms waits. Status remained healthy at 48000
Hz, with heartbeat 1 then 2. This does not show that the protection
algorithm processed the same number of samples as in the powered run.
The stream counters remained at the 16384 setup bytes throughout.
The .start response took 12326.6 ms and the stream interval 2744326 us.
Free arena on .chip was 1043280 B. Stock A5 B recovered at 04:49:47 UTC.
Evidence is in evidence/private-standby*. Both EL1 and EL2 tests passed.

The firmware image and DSP resume alone did not reproduce the logger
indication in this control. Output power and PCM source start still differ
between the two runs. A silent PCM-only control with amplifier and boost
off could separate the two. There is no acoustic or on-panel evidence.

Run python3 -B tests/clock-proof.py for the eleven saved runs. This
iteration adds 32 test T0 and 13 test Python lines only. Totals relative
to mobile are 1830 device T0, 502 ARM, zero device C, 3 host JavaScript,
3 host shell and tests of 963 T0, 826 Python, 435 shell and 349 assembly.

### Silent source with output off, private-zeroctrl

The same physical control now optionally starts the source with exactly
4096 zero stereo frames. At the four checkpoints the consumer had read
1920, 3840, 5760 and 9600 bytes. The final 32768 counters include setup
and source-off. All five excursion and low-VMON readings were zero, as
in standby. .start took 12391.8 ms with a 2763035 us stream interval.
.chip reported 956160 free arena bytes. Stock August A5 slot B with
verity enforcing recovered at 04:54:24 UTC. Both ARM targets passed.

The indication has only been observed in the powered, muted condition.
A working PCM consumer alone did not produce it. The status words come
from separate boots and the unpowered protection heartbeat only advanced
from 1 to 2. The tests do not prove identical processing inside the DSP,
and cannot identify a damaged speaker or determine acoustic output.
The further dependency is the meaning and validity interval of the
CSPL low VMON logger field when the power stage is muted. Do not infer
a safe unmute condition from these observations or clear the indicator.

Use bash tests/build-speaker.sh PHASE instead of redirecting join.py
manually. It validates the phase and refuses an existing output or log.
Only negative paths for the new wrapper have been tested. Saved launches
are not run by the wrapper. Use python3 -B tests/clock-proof.py for the
twelve saved records and see evidence/private-zeroctrl.sha256.

An earlier private-silence build stdout log was overwritten by a name
collision before any rebuild or launch. Its original manifest remains in
place. The original build log hash will no longer match. The separate
CPU trace evidence/silence-check.log remains. The original signed RAM
image, USB transcript and boot log all match their original hashes.
A separate offline verification of the retained image with avbtool and
the existing public key also passed. The replacement build log explicitly
identifies itself as a revalidation. Check it independently with
sha256sum -c evidence/private-silence-reverified.sha256.

Since standby the tests added 9 T0, 8 Python and 16 shell lines.
Cumulative changes above mobile include 1830 device T0, 502 assembly,
zero C, 3 host JavaScript and 3 host shell lines. Tests add 972 T0,
834 Python, 451 shell and 349 assembly lines. From the previous offline
sync milestone this is +58 device T0, +0 ARM, +0 C, +77 test T0,
+83 test Python and +16 test shell lines. The deferred migration design
is in src/arm/SELF_HOSTING.md. The 16 s Afterglow-Glass-Tide.webm file
in evidence is the offline reference. It is not a recording of the phone.

### Separating output-stage power from PCM and output mute

These are two additional temporary Oriole RAM runs. Both used the stock
protection DSP, the default internal converter current limit for the right
speaker, and digital mute 0x4cf throughout. Neither started the PCM source,
rendered a scene, requested an input stream or cleared a logger value.
The .score fields in these diagnostic images carry raw peak-excursion
reports. The .first fields hold a return code followed by logger values.
The .faults slots hold time markers relative to entry to watchMuted after
power-up, offset by one so zero identifies a skipped observation. They
do not time the actual power transition.

In private-hardmute the hardware mute stayed asserted. In private-rxmute
the serial input gate followed the matched Google driver sequence. In
aosp/sound/soc/soc-dapm.c the AIF input has power-up priority 5 and the
output driver 12. In private/google-modules/amplifiers/cs35l41/cs35l41.c
lines 2377–2470 the ASPRX POST_PMU handler opens the gate with an enabled
input. This second diagnostic verified both receive slots enabled, power
stage and converter off and digital mute present before that transition.
It checked digital mute and the expected gate state at the powered sample.
EL1 and EL2 exercises checked mute loss and alarm stops. The second also
tested refusal on missing RX enables, active output and lost digital mute.

| Measurement on the phone | Both mutes | ASPRX order |
| --- | ---: | ---: |
| Setup and final PCM counters, bytes | 16384 | 16384 |
| Low voltage flag before and after power | 0 to 1 | 0 to 1 |
| Peak excursion, raw, before and after | 0 to 5974 | 0 to 5974 |
| First observation return code | 70 | 70 |
| DSP state and error | 0 and 0 | 0 and 0 |
| DSP heartbeat | 2 to 16 | 2 to 16 |
| Stream interval including amplifier setup, us | 2724930 | 2730250 |
| USB .start, ms | 12334.7 | 12340.0 |
| Free arena at .chip, bytes | 1030128 | 1025960 |
| Verified A5 B recovery UTC, Dec 28 | 05:00:28 | 05:04:44 |

Both stopped at the first powered check. No later samples were taken.
The result does not require a song, PCM start or asserted hardware mute.
It does not establish a failed speaker, a duration or a signal level.
The matched wm_adsp control flags describe how to read the field. They
do not define its validity window or a safe action on a nonzero value.
The independent Cheetah notes at
https://github.com/omamobile/omamobile/blob/main/device/cheetah/AOC-PLAN.md
describe a low sense amplitude. They are for another model and cannot
establish the Oriole protection contract. A Cirrus or Google definition
for CSPL algorithm 0xcd revision 0x1d3100, specifically the conditions
for BDLOG_VMON_LOW_FLAG at startup under digital mute, would resolve
this ambiguity. Playback stays stopped. No display or room audio was used.

Run python3 -B tests/clock-proof.py to replay the 14 recorded runs
including the two different gate checks. See evidence/rxmute-proof.log,
evidence/private-hardmute.sha256 and evidence/private-rxmute.sha256.
The existing private-silence revalidation caveat still applies separately.

Tests only since zeroctrl. The first change added 32 T0 and 17 Python
lines. The second added 14 T0 and 22 Python lines. The wrapper was edited
with zero net line change. Totals above mobile are 1830 device T0,
502 ARM, 0 device C, 3 host JavaScript, 3 host shell and tests of
1018 T0, 873 Python, 451 shell and 349 assembly lines. Generated test
images and logs are excluded. The Wi-Fi and ARM migration baselines
remain unchanged.

### Offline preview sync and remaining physical evidence

Run python3 -B tests/preview-sync.py from the project root on giraffe.
This reads the original guest output in out/glow.bgr and out/tide.wav
and the existing evidence/Afterglow-Glass-Tide.webm file. Both raw
streams must match the native ARM test reference hashes. The test uses
ffmpeg and ffprobe only on files. It opens no microphone or camera.

The WebM decoded to 960 video frames and 768000 audio sample frames.
Every decoded presentation timestamp was within 1 ms of the nominal
stream clock. This tests container timing. The independent content
comparison uses one second of 9 by 18 luma samples and two seconds of
the downmixed music at offsets 1, 5, 9 and 13 seconds. Correlation scores
exceeded 0.99 in each window. Measured lag was zero on the 20 ms audio
and one-frame video grids. Independent observation-window shifts found
the expected +120 and -80 ms audio delays and both six-frame (100 ms)
video shifts at all four locations. Still pictures and silence failed
the match. See evidence/av-offsets.log and evidence/av-offsets.sha256.
No acoustic latency, panel refresh or physical sync can be inferred.

The matched Oriole speaker firmware's descriptor for BDLOG_VMON_LOW_FLAG
has a zero-length description. The adjacent peak and limiter fields and
the CSPL state and error controls also have no descriptions. The register
layout alone cannot establish whether a nonzero value indicates a fault
or simply insufficient voltage for an estimate at mute. A physical
playback claim still needs actual visible and acoustic evidence.

Only the offline Python test changed, adding 59 lines. Relative to mobile,
tests total 1018 T0, 932 Python, 451 shell and 349 assembly lines. Device
and host changes remain 1830 T0, 502 ARM, zero C, 3 JavaScript and 3 shell.

## Physical panel and combined playback

The Pixel can present the demo through the inherited plane. The earlier
unavailable result came from an overly narrow preflight. panel.t0 now
checks both live banks using the same geometry and trigger checks as
the working first-light code. It accepts a single bounded display view
and checks the trigger again after the first full copy. No plane or mode
change.

prism and prism2 requested all 960 frames with checksum 3575033610,
333344 transient bytes and no skips in 16013798 and 16013385 us.
The initial camera encode failed. The repeat used VP9, yielding 552
camera frames at 30 Hz. All four physical scenes are visible. The
camera cannot measure each 60 Hz scan. See evidence/Afterglow-Pixel6-live.png
and evidence/Afterglow-Pixel6-screen.webm. No audio track was captured.
Both runs recovered to the checked August B build with verity enforcing.

prismav combines this with the signed audio processor and right-channel
path. The low VMON logger indication recurred with exactly the same
5974 initial excursion at muted startup in the silent controls above.
The matched driver does not gate playback on this statistic. Its precise
meaning remains uncertain. amp-level.t0 accepts only a clean startup or
that specific baseline, keeps reading the flags and stops on any new
low indication after a valid sample, abnormal mute, excursion or thermal
alarm. No logger reset or gain increase. Hardware protection, fault,
clock and calibration checks remain active. The DSP selected default
calibration. The digital output level stayed at −36 dB.

prismav opened at silent sample 960, consumed 768000 music frames,
closed and drained with matched counters at 3097984. Measured 16048980 us
including the silent lead. It presented 944 scenes with 16 skipped
and peak transient use of 361736 bytes. The DSP excursion maximum
rose from 5974 to 58379 in seven steps. The VMON indication persisted
through all 65 samples and the power meter read zero. No other alarm.
All four camera sections matched the reference with a 1133 ms start
offset. Only the first acoustic window returned a peak and its timing
was inconsistent. No acoustic match was established. The USB session
closed and the stock check passed. The in-memory score matcher saves
only aggregate results. The camera output is video-only.

Source increments over the preceding audio checkpoint, including comments
and blanks and excluding generated packages, documentation and evidence,
are 14 device T0 for the panel, 18 shell and 29 Python test lines for
the panel capture and replay, then 13 device T0, 6 T0 test lines and
153 Python test lines for combined playback. No ARM, C, interpreter,
compiler or host tool additions in those two steps.

### Cadence and first optimization trial

prismfit interpolates presentation time for at most 479 stereo frames
after an observed counter update. Only the real counter drives PCM refill,
completion and underrun checks. It measured positive steps of 480 to 960
samples. Worst observed pre-draw checks, scene with presentation, and
whole pump were 5011, 12027 and 19765 us respectively. Peaks can occur
on different iterations. The 16.67 ms period was exceeded. The 16043638 us
test still skipped 16 frames with 944 presentations. The peak temporary
arena cost was 361904 bytes with 931176 remaining after playback.
The camera recognized all four sections. The approved webcam returned
zero for all 931200 samples even though both read-only software and
hardware mixer queries indicated unmuted at 100 percent. That input
is inconclusive. No mixer settings or gain were changed. The phone
returned to stock B. No later tests in this series used a microphone.

prismorbit used &orbit compileTree in the private build. EL1 and EL2
exercises and the normal packed-image CPU path passed. The additional
EL2 arena cost was 111528 bytes. On the Pixel it reached the USB prompt
with 1430904 bytes available, a reduction of 110640. Video stopped at
a blue frame as the planet scene was due. The host did not receive the
.start reply in 41 s and reported USB IN timeout -7. There is no final
score or amplifier report from this run. No root cause is established.
Keep this image retired. The stock A5 check passed at 11:58:17 UTC
on December 28, following the automatic recovery.

Source increments for prismfit were 17 T0 in cadence.t0, 5 T0 and
14 Python test lines. The compiled trial added 2 Python test lines,
including its one generated T0 call. The log replay grew 17 Python
lines. Generated bundles, logs, media and local opaque inputs are
excluded from the source totals.

### Final combined run with precomputed coordinates

prismcache leaves Afterglow.t0 unchanged and replaces only orbit in
the private build with orbit.t0. Precompute the fixed Q10 offsets
once for both halves. Two ordinary 2624-element vectors occupy 41984
backing bytes. tests/orbit-check.py compared all pixels and music
samples of frames 645 to 884 against the reference on EL1 and EL2.
All 240 frames and 192000 stereo pairs matched exactly at both levels.
The packaged entry also passed all four checks. No compiled orbit in
this image. Private RAM image SHA256
a6e671f86fbba2574563fe8051cda1974f30499995ac7d350e46c9588f408df3.

On the phone, 960 presentations, checksum 3575033610 and zero skipped
scenes on the 16 s music timeline. Total 16044873 us including the
nominal 50 ms lead. Successful drain and shutdown with 768000 music
frames and no reported audio underrun. Same right DSP excursion and
flags as prismav. Maxima 5007 us checks, 10789 us rendering and
presentation, 19105 us whole pump. Individual updates can still
exceed 16.67 ms. Peak transient arena 305800 bytes, down 56104 from
prismfit. 888232 bytes available after playback. The August A5 slot
B boot with enforcing verity passed at 12:03:11 UTC on Dec 28.
The phone was never flashed for Afterglow.

The 30 fps camera recorded 582 silent frames. Reference matching
on the four scenes gave the same offset of 26 camera frames with
scores 0.932, 0.837, 0.914 and 0.865. tests/phone-preview.py trims
480 frames starting there and overlays the original digital score.
No measurement of physical microphone-to-panel sync is available.
A nearby listener during a replay or a functioning acoustic input
is still needed to confirm the sound.

Run python3 -B tests/prism-proof.py for the saved physical results,
including the failed candidate and its recovery. Run python3 -B
tests/clock-proof.py for the earlier audio checks. The historical
build names are single-use. On a fresh checkout with the same private
inputs run python3 -B tests/orbit-check.py against the existing
reference render before bash tests/build-speaker.sh prismcache.
Private assets, builds, hashes and logs stay local.

Final increment from prismorbit is 20 device T0 source lines for the
alternative orbit and 74 Python lines across packaging, parity, replay
and preview. Whole tree physical source deltas against the mobile Wi-Fi
baseline, counting blank lines and comments, exclude generated outputs
and this documentation. The separate variant source and original demo
are both counted. Build-time edits inside tests/join.py count as Python.

| Layer | Lines added |
|---|---:|
| T0 audio and diagnostic paths | 1403 |
| T0 music, graphics and timing helpers | 87 |
| Original T0 demo | 361 |
| T0 panel | 23 |
| Alternative T0 orbit | 20 |
| Total device T0 | 1894 |
| ARM transport and graphics | 235 + 267 |
| Device C, compiler and interpreter | 0 |
| Host JavaScript and shell | 3 + 3 |
| Tests T0, Python, shell and ARM | 1029 + 1221 + 469 + 349 |

Relative to the previous audio checkpoint, these steps added 64 T0 device lines, 11 T0 test lines,
289 Python test lines and 18 shell test lines. No new ARM or C.

### Independent acoustic verification, 2026-12-28 12:10 UTC

The second run of the identical private prismcache image used
tests/replay.sh --meter. All checks are preserved including preflight,
serial, RAM image hash and post-boot A5. Only the evidence basename
changed in its launch script. The script refuses to overwrite a run.
The score and sound driver are unchanged. A5 B with enforcing verity
was confirmed before launch and again at 12:10:55 UTC.

The 19.4 s camera take showed all four scenes. The score drained all
768000 stereo frames. 960 presentations, checksum 3575033610, no skipped
scenes, 16049525 us with the 50 ms lead, 305800 peak temporary bytes and
888088 bytes left at the chip report. The slowest update was 19132 us.
This is 60 presentations per second of music, with individual variation.
The 30 Hz camera does not establish the panel refresh count.

The live 48 kHz webcam feed returned 931200 exact zero samples. Nine
queries during playback reported RUNNING, unmuted at 100 percent,
with the FFmpeg recording stream uncorked. Only match scores and counts
are retained with silent camera footage. A separate short status check
did not get its assumed sample count when using wall timestamps. No
levels or audio conclusion were taken from that check. The normal
FFmpeg path resets timestamps by sample index and got exactly 931200.

The FFmpeg control used silent video with the known digital score
attenuated 36 dB and delayed 41600 samples. The third section has a
strong repeat two seconds later. When three independent strong peaks
agree within 10 ms of the median, the matcher checks the remaining
section in that same interval, without using a video hint. All four
must exceed 8 peak/background and match the picture within 50 ms.
The digital control correctly measured 866.67 ms in each section.
Noise alone failed. This control tests the detector only.

Insta360 documents Original as the Link 2C Pro mode for unfiltered
sound. The camera remembers its last mode. Fedora exposed one gain
and mute control. The actual internal noise reduction mode is unknown.
See https://onlinemanual.insta360.com/link2cpro/en-us/operate-guide/audio-set/audio-mic
and https://onlinemanual.insta360.com/link2cpro/en-us/faq/compatibility .
No host setting changes or alternate microphones. Do not infer either
silence or audible sound from the DSP counters or this input. Do not
repeat the unchanged zero-input test.

Use bash tests/replay.sh --check for offline preflight and
python3 -B tests/prism-proof.py to verify the evidence. With a listener
beside the Pixel, bash tests/replay.sh --listen performs an ordinary
RAM boot and recovery, without microphone or camera access. Music should
start with the title, change at the tunnel, ribbons and planet transitions
and end with the returning title. It takes about 65 s to reach playback.
The listener must confirm what they actually heard. Phone footage with
an overlaid reference is unsuitable for this test.

Added 35 Python and 30 shell lines in tests. Current totals over mobile
are 1256 Python, 499 shell, 1029 T0 and 349 ARM test lines. Device
deltas unchanged at 1894 T0, 502 ARM, zero C and zero compiler changes.
