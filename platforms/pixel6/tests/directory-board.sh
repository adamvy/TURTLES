set -eu
sed -i "/^words.audioQuery=/a words.audioPages='audio_pages'; words.audioDirectory='audio_directory';" "$1/build.mjs"
