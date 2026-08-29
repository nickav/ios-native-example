#!/bin/bash

if ! xcrun simctl help >/dev/null 2>&1; then
  echo "xcrun simctl not found (install Xcode)" >&2
  exit 1
fi

DURATION="$1"
OUT="$2"
[ -z "$OUT" ] && OUT="record_$(date +%Y%m%d_%H%M%S).mp4"

xcrun simctl io booted recordVideo --codec h264 --force "$OUT" &
REC_PID=$!

if [ -n "$DURATION" ]; then
  echo "Recording ${DURATION}s to $OUT ..."
  sleep "$DURATION"
else
  echo "Recording... press Enter to stop."
  read -r
  echo "Stopping..."
fi

kill -INT "$REC_PID" 2>/dev/null
wait "$REC_PID" 2>/dev/null

echo "Saved $OUT"
