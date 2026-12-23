#!/usr/bin/env bash
# Install the ffmpeg/ffprobe the published image ships, for CI.
# The backend tests need ffmpeg on PATH, and some of them assert what this
# exact build supports, so the distribution's package is not a substitute.
# The binaries are taken from the base image fork-deploy.yml builds on, with
# their libraries and loader, so they do not depend on the runner's OS version.
set -euo pipefail

image="${FFMPEG_SOURCE_IMAGE:-ghcr.io/dispatcharr/dispatcharr:base}"
dest="${FFMPEG_DEST:-/opt/fork-ffmpeg}"
as_root=""; [[ "$(id -u)" == 0 ]] || as_root=sudo

$as_root mkdir -p "$dest"
# shellcheck disable=SC2016
docker run --rm --entrypoint bash "$image" -c '
  set -euo pipefail
  mkdir -p /bundle/lib
  cp -L "$(command -v ffmpeg)" "$(command -v ffprobe)" /bundle/
  for bin in /bundle/ffmpeg /bundle/ffprobe; do ldd "$bin"; done \
    | grep -oE "/[^ ]+" | grep -v ":$" | sort -u | xargs cp -Lt /bundle/lib
  tar -C /bundle -c .
' | $as_root tar -C "$dest" -x --no-same-owner

for tool in ffmpeg ffprobe; do
  $as_root tee "/usr/local/bin/$tool" >/dev/null <<SH
#!/bin/sh
exec "$dest/lib/ld-linux-x86-64.so.2" --library-path "$dest/lib" "$dest/$tool" "\$@"
SH
  $as_root chmod 755 "/usr/local/bin/$tool"
done

ffmpeg -version | head -n 1
ffprobe -version | head -n 1
