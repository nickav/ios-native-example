#!/bin/bash

if ! xcrun simctl help >/dev/null 2>&1; then
  echo "xcrun simctl not found (install Xcode)" >&2
  exit 1
fi

OUT="$1"
[ -z "$OUT" ] && OUT="screenshot_$(date +%Y%m%d_%H%M%S).png"

xcrun simctl io booted screenshot "$OUT" || exit 1

echo "Saved $OUT"
