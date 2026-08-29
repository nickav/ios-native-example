#!/bin/bash

APP=NativeExample
BUNDLE_ID=com.example.NativeExample

MIN_IOS=13.0
[ -z "$SIM_DEVICE" ] && SIM_DEVICE="iPhone"

BUILD=build
APPDIR="$BUILD/$APP.app"

check() {
  if ! xcode-select -p >/dev/null 2>&1; then
    echo "Xcode command line tools not found. Run: xcode-select --install"
    return 1
  fi

  SDK=$(xcrun --sdk iphonesimulator --show-sdk-path 2>/dev/null)
  if [ -z "$SDK" ] || [ ! -d "$SDK" ]; then
    echo "iPhoneSimulator SDK not found"
    return 1
  fi

  CLANG=$(xcrun --sdk iphonesimulator --find clang 2>/dev/null)
  if [ ! -x "$CLANG" ]; then
    echo "clang not found in the iPhoneSimulator toolchain"
    return 1
  fi

  ARCH=$(uname -m)
  TARGET="$ARCH-apple-ios$MIN_IOS-simulator"

  return 0
}

sim_udid() {
  xcrun simctl list devices available | awk -F '[()]' -v d="$SIM_DEVICE" '
    $0 ~ d && $0 ~ /\(Booted\)/ { print $(NF-3); exit }
  '
  return 0
}

sim_udid_any() {
  xcrun simctl list devices available | awk -F '[()]' -v d="$SIM_DEVICE" '
    $0 ~ d { print $(NF-3); exit }
  '
}

boot() {
  local udid
  udid=$(sim_udid_any)
  if [ -z "$udid" ]; then
    echo "No iOS Simulator matching \"$SIM_DEVICE\" is available."
    echo "Install a runtime with: xcodebuild -downloadPlatform iOS"
    echo "List devices with:      xcrun simctl list devices"
    return 1
  fi

  open -a Simulator
  xcrun simctl bootstatus "$udid" -b >/dev/null 2>&1

  SIM="$udid"
  return 0
}

build() {
  rm -rf "$APPDIR"
  mkdir -p "$APPDIR"

  "$CLANG" \
    -isysroot "$SDK" \
    -target "$TARGET" \
    -fobjc-arc \
    -fmodules \
    -O2 \
    -Wall \
    -DGLES_SILENCE_DEPRECATION \
    -framework UIKit \
    -framework QuartzCore \
    -framework OpenGLES \
    -framework Foundation \
    -o "$APPDIR/$APP" \
    src/main.m || return 1

  cp Info.plist "$APPDIR/Info.plist"
  cp src/vertex.glsl src/fragment.glsl "$APPDIR/"

  codesign --force --sign - --timestamp=none "$APPDIR" || return 1

  echo "built $APPDIR"
  return 0
}

install() {
  boot || return 1
  xcrun simctl install "$SIM" "$APPDIR" || return 1
  return 0
}

launch() {
  boot || return 1
  xcrun simctl launch "$SIM" "$BUNDLE_ID" || return 1
  return 0
}

remove() {
  boot || return 1
  xcrun simctl uninstall "$SIM" "$BUNDLE_ID" || return 1
  return 0
}

log() {
  boot || return 1
  xcrun simctl spawn "$SIM" log show --style compact --last 2m \
    --predicate "process == \"$APP\"" || return 1
  return 0
}

go() {
  build || return 1
  install || return 1
  launch || return 1
  return 0
}

run() {
  install || return 1
  launch || return 1
  return 0
}

check || exit 1

case "$1" in
  "run")
    run
    ;;
  "build")
    build
    ;;
  "remove")
    remove
    ;;
  "install")
    install
    ;;
  "launch")
    launch
    ;;
  "log")
    log
    ;;
  "clean")
    rm -rf "$BUILD"
    ;;
  "")
    go
    ;;
  *)
    echo "Usage: $0 [command]"
    echo "By default build, install and run the .app on the iOS Simulator."
    echo ""
    echo "Optional [command] can be:"
    echo "  run       - only install and run the .app"
    echo "  build     - only build the .app bundle"
    echo "  remove    - uninstall the .app from the simulator"
    echo "  install   - only install the .app on the booted simulator"
    echo "  launch    - only launch the already installed .app"
    echo "  log       - show recent app log output"
    echo "  clean     - remove the build directory"
    ;;
esac
