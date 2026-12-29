set -eu
sed -i "/^words.audioQuery=/a words.audioPages='audio_pages';" out/audio-box/build.mjs
