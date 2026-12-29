#!/bin/bash
set -eo pipefail
cd "$(dirname "$0")"
test -c "${TURTLES_CAMERA:?Select the dedicated phone camera}"
mode=pads
if [[ ${1:-} == --active ]]; then mode=active; fi
if [[ ${1:-} == --power ]]; then mode=power; fi
if [[ ${1:-} == --pma ]]; then mode=pma; fi
if [[ ${1:-} == --cal ]]; then mode=cal; fi
if [[ ${1:-} == --rc ]]; then mode=rc; fi
if [[ ${1:-} == --wl ]]; then mode=wl; fi
if [[ ${1:-} == --train ]]; then mode=train; fi
if [[ ${1:-} == --lane ]]; then mode=lane; fi
if [[ ${1:-} == --enum ]]; then mode=enum; fi
if [[ ${1:-} == --bars ]]; then mode=bars; fi
if [[ ${1:-} == --chip ]]; then mode=chip; fi
if [[ ${1:-} == --span ]]; then mode=span; fi
if [[ ${1:-} == --cores ]]; then mode=cores; fi
if [[ ${1:-} == --board ]]; then mode=board; fi
if [[ ${1:-} == --rom ]]; then mode=rom; fi
if [[ ${1:-} == --desc ]]; then mode=desc; fi
if [[ ${1:-} == --banks ]]; then mode=banks; fi
if [[ ${1:-} == --wake ]]; then mode=wake; fi
if [[ ${1:-} == --halt ]]; then mode=halt; fi
if [[ ${1:-} == --block ]]; then mode=block; fi
if [[ ${1:-} == --piece ]]; then mode=piece; fi
if [[ ${1:-} == --fast ]]; then mode=fast; fi
if [[ ${1:-} == --whole ]]; then mode=whole; fi
if [[ ${1:-} == --sliced ]]; then mode=sliced; fi
if [[ ${1:-} == --receipt ]]; then mode=receipt; fi
if [[ ${1:-} == --settled ]]; then mode=settled; fi
if [[ ${1:-} == --local ]]; then mode=local; fi
if [[ ${1:-} == --vars ]]; then mode=vars; fi
if [[ ${1:-} == --ca7 ]]; then mode=ca7; fi
if [[ ${1:-} == --start ]]; then mode=start; fi
if [[ ${1:-} == --rings ]]; then mode=rings; fi
log=evidence/giraffe-$mode.log
test ! -e "$log"
cmp ../../72-turtles-t0.rules /etc/udev/rules.d/72-turtles-t0.rules
python3 giraffe.py --august
{
    for i in {1..122}; do
        if grep -qF '[18] t0>' "$log" 2>/dev/null; then break; fi
        sleep 1
    done
    grep -qF '[18] t0>' "$log" || exit 1
    ffmpeg -nostdin -loglevel error -f v4l2 -input_format mjpeg -video_size 1920x1080 -i "$TURTLES_CAMERA" -t 9 -vf 'crop=750:460:585:406,transpose=2' -an -c:v ffv1 evidence/giraffe-$mode.mkv </dev/null &
    camera=$!
    cmds=(.free .profile .gates .pins .hold .held .phy .osc .auto .route .modes .pads .free .pads '2 meter' '8 meter' .free :quit)
    if [[ $mode == active ]]; then
        cmds=(.free .profile .gates .pins .hold .held .phy .osc .auto .route .pads .active .pads .held .route .modes .free :quit)
        expected=('.+' 11 255 0 1 1 0 1 1 15 0 9011 9011 1 15 '.+' '.+' bye)
    fi
    if [[ $mode == power || $mode == pma ]]; then
        cmds=(.free .level .profile .gates .pins .hold .held .phy .osc .auto .route .pads .power .cycleUs .phy .held .free :quit)
        expected=('[0-9]+' '[12]' 11 255 0 1 1 0 1 1 15 0 21 '[0-9]+' 0 1 '[0-9]+' bye)
    fi
    if [[ $mode == pma ]]; then
        cmds=(.free .level .profile .gates .pins .hold .phy .osc .auto .route .pads .pma .cycleUs .auto .phy .held .free :quit)
        expected=("[0-9]+" "[12]" 11 255 0 1 0 1 1 15 0 "[34]1" "[0-9]+" 1 0 1 "[0-9]+" bye)
    fi
    if [[ $mode == cal ]]; then
        cmds=(.free .level .profile .gates .pins .hold .phy .osc .auto .route .cal .resetBit .cycleUs .calBytes .auto .held .free :quit)
        expected=("[0-9]+" 2 11 255 0 1 0 1 1 15 "1[0-7]1" "[012]" "[0-9]+" "[0-9]+" 1 1 "[0-9]+" bye)
    fi
    if [[ $mode == rc ]]; then
        cmds=(.free .level .profile .gates .pins .hold .phy .osc .auto .route .root .rootStatus .cycleUs .calBytes .auto .held .free :quit)
        expected=("[0-9]+" 2 11 255 0 1 0 1 1 15 171 "[0-5]" "[0-9]+" "[0-9]+" 1 1 "[0-9]+" bye)
    fi
    if [[ $mode == wl ]]; then
        cmds=(.free .level .profile .gates .pins .hold .phy .osc .auto .route .root .rootStatus .phy .wlUs .pins .held .free :quit)
        expected=("[0-9]+" 2 11 255 0 1 0 1 1 15 171 5 0 "[2-9][0-9]{5}" 10 1 "[0-9]+" bye)
    fi
    if [[ $mode == train || $mode == lane ]]; then
        cmds=(.free .level .profile .gates .pins .hold .train .stage .command .caps .state .speed .width .l0Us .cycleUs .held .free :quit)
        expected=("[0-9]+" 2 11 255 0 1 "1[0-7]1" "[0-7]" "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" 1 "[0-9]+" bye)
    fi
    if [[ $mode == enum ]]; then
        cmds=(.free .level .profile .gates .hold .enum .stage .state .speed .width .cfg .vendor .device .epCmd .cycleUs .held .free :quit)
        expected=("[0-9]+" 2 11 255 1 "1[0-7]1" "[0-7]" "[0-9]+" "[0-9]+" "[0-9]+" "[0-4]" "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" 1 "[0-9]+" bye)
    fi
    if [[ $mode == bars ]]; then
        cmds=(.free .profile .gates .hold .bars .stage .cfg .vendor .device .epCmd .type0 .size0 .type2 .size2 .cycleUs .held .free :quit)
        expected=("[0-9]+" 11 255 1 "1[0-7]1" "[0-7]" "[0-4]" "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" 1 "[0-9]+" bye)
    fi
    if [[ $mode == chip ]]; then
        cmds=(.free .profile .gates .hold .chip .stage .cfg .device .epCmd .size0 .size2 .mapStage .chipId .rev .cycleUs .held .free :quit)
        expected=("[0-9]+" 11 255 1 "1[0-7]1" "[0-7]" "[0-4]" "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" "[0-5]" "[0-9]+" "[0-9]+" "[0-9]+" 1 "[0-9]+" bye)
    fi
    if [[ $mode == span ]]; then
        cmds=(.free .profile .gates .hold .asset .span .stage .cfg .epCmd .size2 .mapStage .chipId .rev .coverage .cycleUs .held .free :quit)
        expected=("[0-9]+" 11 255 1 1763971 "1[0-7]1" "[0-7]" "[0-4]" "[0-9]+" "[0-9]+" "[0-5]" "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" 1 "[0-9]+" bye)
    fi
    if [[ $mode == cores || $mode == rom ]]; then
        cmds=(.free .profile .gates .hold .asset .cores .stage .mapStage .fabric .romPage .words .cpuTag .ramTag .pciTag .cycleUs .held .free :quit)
        expected=("[0-9]+" 11 255 1 1763971 "1[0-7]1" "[0-7]" "[0-5]" "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" 1 "[0-9]+" bye)
    fi
    if [[ $mode == board ]]; then
        cmds=(.free .profile .gates .hold .hwStage .majorTag .minorTag .skuClass .board .stage .mapStage .fabric .romPtr .chipId .cycleUs .held .free :quit)
        expected=("[0-9]+" 11 255 1 "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" "1[0-7]1" "[0-7]" "[0-5]" "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" 1 "[0-9]+" bye)
    fi
    if [[ $mode == desc ]]; then
        cmds=(.free .profile .gates .hold .cores .stage .mapStage .words .cpuPage .cpuWrap .ramPage .ramWrap .pciPage .pciWrap .cycleUs .held .free :quit)
        expected=("[0-9]+" 11 255 1 171 7 "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" 1 "[0-9]+" bye)
    fi
    if [[ $mode == banks ]]; then
        cmds=(.free .profile .gates .hold .banks .stage .mapStage .bankStep .clockBits .resetTag .nRam .nRom .ramBytes .cycleUs .chipId .held .free :quit)
        expected=("[0-9]+" 11 255 1 171 7 "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" 1 "[0-9]+" bye)
    fi
    if [[ $mode == wake ]]; then
        cmds=(.free .profile .gates .hold .wake .stage .mapStage .bankStep .wrappers .clockBits .resetTag .nRam .nRom .ramBytes .cycleUs .held .free :quit)
        expected=("[0-9]+" 11 255 1 171 7 "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" 1 "[0-9]+" bye)
    fi
    if [[ $mode == halt ]]; then
        cmds=(.free .profile .gates .hold .halt .stage .mapStage .bankStep .ramBytes .cpuWraps .loadStep .powerTag .cpuBits .cpuReset .cycleUs .held .free :quit)
        expected=("[0-9]+" 11 255 1 171 7 "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" 1 "[0-9]+" bye)
    fi
    if [[ $mode == block || $mode == piece || $mode == fast ]]; then
        cmds=(.free .profile .gates .hold .block .stage .mapStage .ramBytes .coverage .loadStep .chunkUs .chunkBytes .written .cycleUs .chipId .held .free :quit)
        expected=("[0-9]+" 11 255 1 171 7 "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" 1 "[0-9]+" bye)
    fi
    if [[ $mode == whole || $mode == sliced ]]; then
        cmds=(.free .profile .gates .hold .firmware .stage .mapStage .ramBytes .coverage .loadStep .chunkUs .chunkBytes .written .cycleUs .chipId .held .free :quit)
        expected=("[0-9]+" 11 255 1 171 7 "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" 1 "[0-9]+" bye)
    fi
    if [[ $mode == receipt ]]; then
        cmds=(.free .profile .gates .hold .firmware .written .loadStep .mapStage .stage .cycleUs .chunkUs .chunkBytes .result .cfg .rootStatus .held .free :quit)
        expected=("[0-9]+" 11 255 1 "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" 1 "[0-9]+" bye)
    fi
    if [[ $mode == settled || $mode == local ]]; then
        cmds=(.free .profile .gates .hold .firmware .written .loadStep .mapStage .stage .cycleUs .chunkUs .chunkBytes .result .cfg .offStep .held .free :quit)
        expected=("[0-9]+" 11 255 1 "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" 1 "[0-9]+" bye)
    fi
    if [[ $mode == vars ]]; then
        cmds=(.free .profile .gates .hold .vars .seed1 .seed2 .seed3 .firmware .written .loadStep .mapStage .cycleUs .cfg .offStep .held .free :quit)
        expected=("[0-9]+" 11 255 1 21388 48 96 128 171 1763971 15 5 "[0-9]+" 4 20 1 "[0-9]+" bye)
    fi
    if [[ $mode == ca7 ]]; then
        cmds=(.free .profile .gates .hold .vars .seed1 .seed2 .seed3 .firmware .loadStep .api .flows .queues .readyUs .cycleUs .held .free :quit)
        expected=("[0-9]+" 11 255 1 21388 48 96 128 "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" 1 "[0-9]+" bye)
    fi
    if [[ $mode == start ]]; then
        cmds=(.free .profile .gates .hold .vars .seed1 .seed2 .seed3 .firmware .loadStep .api .flows .queues .readyUs .cycleUs .held .free :quit)
        expected=("[0-9]+" 11 255 1 21388 48 96 128 "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" 1 "[0-9]+" bye)
    fi
    if [[ $mode == rings ]]; then
        cmds=(.free .profile .gates .hold .vars .seed1 .seed2 .seed3 .firmware .loadStep .api .indexBytes .mapStage .readyUs .cycleUs .held .free :quit)
        expected=("[0-9]+" 11 255 1 21388 48 96 128 171 "[0-9]+" 7 "[0-9]+" "[0-9]+" "[0-9]+" "[0-9]+" 1 "[0-9]+" bye)
    fi
    [[ $mode == pads ]] || test "${#expected[@]}" = "${#cmds[@]}" || { echo :quit; wait "$camera"; exit 1; }
    i=0
    for cmd in "${cmds[@]}"; do
        echo "$cmd" >&2
        echo "$cmd"
        if [[ $mode != pads ]]; then
            pat="^\[$((18-i))\] t0> ${expected[i]}  \[0,"
            for j in {1..115}; do grep -Eq "$pat" "$log" && break; sleep 0.1; done
            grep -Eq "$pat" "$log" || { echo :quit; wait "$camera"; exit 1; }
            i=$((i+1))
        fi
        if [[ $cmd == *meter ]]; then sleep 2; else sleep 0.36; fi
    done
    wait "$camera"
} | sh console.sh --"$mode" 2>&1 | tee "$log"
