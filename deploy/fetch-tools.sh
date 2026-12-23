#!/bin/sh
# fetch-tools.sh GOOS GOARCH DIR puts the media tools the server runs into DIR: jellyfin-ffmpeg's
# portable ffmpeg and ffprobe, and yt-dlp's standalone build, for themes from ThemerrDB's links,
# each pinned by checksum. The image and the release archives both take theirs from here.
set -eu

FFMPEG_VERSION=8.1.3-2
YTDLP_VERSION=2026.12.12

goos=$1 goarch=$2 dir=$3
case "$goos/$goarch" in
  linux/amd64)
    ffmpeg=linux64-gpl.tar.xz ffmpeg_sum=1df84d04c4322902dba81c290508cdf3d89524d210b9fe03154bea6c4e3bfbb6
    ytdlp=yt-dlp_linux ytdlp_sum=57fb976d662123be366065e364f0f4a8924007c2988c7b1ca3b309201333cc7a ;;
  linux/arm64)
    ffmpeg=linuxarm64-gpl.tar.xz ffmpeg_sum=6522585818059cc886363fb1dee86ac9b8579fec3b914337fb92974ef9eb9884
    ytdlp=yt-dlp_linux_aarch64 ytdlp_sum=13bfe554bc33a4c476a57f95484ddc3003a67d57381002ce2193005b84cbb81a ;;
  darwin/amd64)
    ffmpeg=mac64-gpl.tar.xz ffmpeg_sum=d394180f1155f84857544a48a99869f5741ccc50c5a1f73d2797429a2b326448
    ytdlp=yt-dlp_macos ytdlp_sum=1f5896e8d8f6a29c97ce1b9831923284cbe852d086a52b9d7286065e5bbed619 ;;
  darwin/arm64)
    ffmpeg=macarm64-gpl.tar.xz ffmpeg_sum=d898cc819e7c4e9219d6410ddbdaada0838f14bec6ff89e283639915394cb43f
    ytdlp=yt-dlp_macos ytdlp_sum=1f5896e8d8f6a29c97ce1b9831923284cbe852d086a52b9d7286065e5bbed619 ;;
  windows/amd64)
    ffmpeg=win64-clang-gpl.zip ffmpeg_sum=b65dd5011a80b5abec08bd559489cf188217238c8e38b5bf553504c974f5694d
    ytdlp=yt-dlp.exe ytdlp_sum=4ecf269cf8d492df9a1e5c8b52658a2b531bb18cb7739045229707fa3d8c76b6 ;;
  *) echo "no media tools for $goos/$goarch" >&2; exit 2 ;;
esac

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
fetch() { # URL SHA256 FILE
  curl -fsSL --retry 5 -o "$3" "$1"
  echo "$2  $3" | sha256sum -c - >/dev/null
}

mkdir -p "$dir"
fetch "https://github.com/jellyfin/jellyfin-ffmpeg/releases/download/v$FFMPEG_VERSION/jellyfin-ffmpeg_${FFMPEG_VERSION}_portable_$ffmpeg" \
  "$ffmpeg_sum" "$work/$ffmpeg"
case "$ffmpeg" in
  *.zip) unzip -q -o "$work/$ffmpeg" ffmpeg.exe ffprobe.exe -d "$dir" ;;
  *) tar -xJf "$work/$ffmpeg" -C "$dir" ffmpeg ffprobe ;;
esac
exe=
[ "$goos" = windows ] && exe=.exe
fetch "https://github.com/yt-dlp/yt-dlp/releases/download/$YTDLP_VERSION/$ytdlp" "$ytdlp_sum" "$dir/yt-dlp$exe"
chmod 755 "$dir/yt-dlp$exe"
