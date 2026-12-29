# Only film the dedicated Pixel crop during the bounded T0 performance.
set -euC
umask 077
log=$1
camera=${TURTLES_CAMERA:?Select the dedicated phone camera}
test -c "$camera"
for i in {1..670}; do
  grep -qF '[16] t0>' "$log-records.log" 2>/dev/null && break
  sleep .2
done
grep -qF '[16] t0>' "$log-records.log"
if [[ "$log" == *prismorbit || "$log" == *prismcache ]]; then sleep 10; else sleep 8; fi
if grep -qF '[15] t0>' "$log-records.log"; then echo 'Already stopped'; exit 0; fi
date -u
timeout 27 ffmpeg -nostdin -n -v error -f v4l2 -input_format mjpeg -video_size 1920x1080 \
  -i "$camera" -t 19.4 -an -vf 'crop=750:460:585:406,transpose=2' -c:v libvpx-vp9 -deadline realtime -cpu-used 6 -row-mt 1 -threads 4 \
  -b:v 1800k -pix_fmt yuv420p "$log-phone.webm"
date -u
