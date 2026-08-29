#!/bin/bash

APP=NativeExample
[ -z "$BUNDLE_ID" ] && BUNDLE_ID=com.example.NativeExample

MIN_IOS=13.0
[ -z "$SIM_DEVICE" ] && SIM_DEVICE="iPhone"
[ -z "$IOS_TARGET" ] && IOS_TARGET=sim

BUILD=build
APPDIR="$BUILD/$APP.app"

if [ "$1" = "clean" ]; then
  rm -rf "$BUILD"
  exit 0
fi

check() {
  if ! xcode-select -p >/dev/null 2>&1; then
    echo "Xcode command line tools not found. Run: xcode-select --install"
    return 1
  fi

  case "$IOS_TARGET" in
    sim)
      SDK_NAME=iphonesimulator
      TARGET="$(uname -m)-apple-ios$MIN_IOS-simulator"
      ;;
    device)
      SDK_NAME=iphoneos
      TARGET="arm64-apple-ios$MIN_IOS"
      ;;
    *)
      echo "IOS_TARGET must be 'sim' or 'device' (got \"$IOS_TARGET\")"
      return 1
      ;;
  esac

  SDK=$(xcrun --sdk "$SDK_NAME" --show-sdk-path 2>/dev/null)
  if [ -z "$SDK" ] || [ ! -d "$SDK" ]; then
    echo "$SDK_NAME SDK not found"
    return 1
  fi

  CLANG=$(xcrun --sdk "$SDK_NAME" --find clang 2>/dev/null)
  if [ ! -x "$CLANG" ]; then
    echo "clang not found in the $SDK_NAME toolchain"
    return 1
  fi

  return 0
}

# --- simulator helpers -------------------------------------------------------

sim_target() {
  SIM=$(xcrun simctl list devices available | awk -F '[()]' -v d="$SIM_DEVICE" '
    $0 ~ d { print $(NF-3); exit }
  ')
  if [ -z "$SIM" ]; then
    echo "No iOS Simulator matching \"$SIM_DEVICE\" is available."
    echo "Install a runtime with: xcodebuild -downloadPlatform iOS"
    echo "List devices with:      xcrun simctl list devices"
    return 1
  fi

  open -a Simulator
  xcrun simctl bootstatus "$SIM" -b >/dev/null 2>&1
  return 0
}

# --- device helpers --------------------------------------------------------

device_target() {
  if [ -z "$DEVICE_UDID" ]; then
    mkdir -p "$BUILD"
    xcrun devicectl list devices --json-output "$BUILD/devices.json" >/dev/null 2>&1
    DEVICE_UDID=$(plutil -extract result.devices.0.identifier raw -o - "$BUILD/devices.json" 2>/dev/null)
  fi
  if [ -z "$DEVICE_UDID" ]; then
    echo "No paired device found."
    echo "Connect an unlocked iPhone (trust this Mac), or set DEVICE_UDID."
    echo "List devices with: xcrun devicectl list devices"
    return 1
  fi
  echo "device: $DEVICE_UDID"
  return 0
}

resolve_signing() {
  if [ -z "$CODESIGN_ID" ]; then
    CODESIGN_ID=$(security find-identity -v -p codesigning | awk -F '"' '
      /Apple Development|iPhone Developer/ { print $2; exit }
    ')
  fi
  if [ -z "$CODESIGN_ID" ]; then
    echo "No signing identity found. Set CODESIGN_ID, or add an Apple ID in"
    echo "Xcode > Settings > Accounts and let it create an Apple Development certificate."
    return 1
  fi

  if [ -z "$PROFILE" ]; then
    PROFILE=$(ls -t "$HOME/Library/MobileDevice/Provisioning Profiles/"*.mobileprovision 2>/dev/null | head -1)
  fi
  if [ -z "$PROFILE" ] || [ ! -f "$PROFILE" ]; then
    echo "No provisioning profile found. Set PROFILE=/path/to/development.mobileprovision"
    echo "(Xcode creates one under ~/Library/MobileDevice/Provisioning Profiles/ after a"
    echo " first signed build, or download a development profile from the Apple portal.)"
    return 1
  fi

  echo "identity: $CODESIGN_ID"
  echo "profile:  $PROFILE"
  return 0
}

# --- build ---------------------------------------------------------------

copy_assets() {
  if [ ! -d assets ] || [ -z "$(ls -A assets 2>/dev/null)" ]; then
    return 0
  fi
  cp -R assets/. "$APPDIR/" || return 1
  rm -f "$APPDIR/.DS_Store"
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
  copy_assets || return 1
  /usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier $BUNDLE_ID" "$APPDIR/Info.plist" >/dev/null

  if [ "$IOS_TARGET" = "device" ]; then
    resolve_signing || return 1
    cp "$PROFILE" "$APPDIR/embedded.mobileprovision"
    security cms -D -i "$PROFILE" > "$BUILD/profile.plist" || return 1
    /usr/libexec/PlistBuddy -x -c "Print :Entitlements" "$BUILD/profile.plist" \
      > "$BUILD/Entitlements.plist" || return 1
    codesign --force --timestamp=none \
      --sign "$CODESIGN_ID" \
      --entitlements "$BUILD/Entitlements.plist" \
      "$APPDIR" || return 1
  else
    codesign --force --sign - --timestamp=none "$APPDIR" || return 1
  fi

  echo "built $APPDIR"
  return 0
}

# --- run / install / launch / remove / log -----------------------------------

install() {
  if [ "$IOS_TARGET" = "device" ]; then
    device_target || return 1
    xcrun devicectl device install app --device "$DEVICE_UDID" "$APPDIR" || return 1
  else
    sim_target || return 1
    xcrun simctl install "$SIM" "$APPDIR" || return 1
  fi
  return 0
}

launch() {
  if [ "$IOS_TARGET" = "device" ]; then
    device_target || return 1
    xcrun devicectl device process launch --terminate-existing \
      --device "$DEVICE_UDID" "$BUNDLE_ID" || return 1
  else
    sim_target || return 1
    xcrun simctl launch "$SIM" "$BUNDLE_ID" || return 1
  fi
  return 0
}

remove() {
  if [ "$IOS_TARGET" = "device" ]; then
    device_target || return 1
    xcrun devicectl device uninstall app --device "$DEVICE_UDID" "$BUNDLE_ID" || return 1
  else
    sim_target || return 1
    xcrun simctl uninstall "$SIM" "$BUNDLE_ID" || return 1
  fi
  return 0
}

log() {
  if [ "$IOS_TARGET" = "device" ]; then
    device_target || return 1
    xcrun devicectl device process launch --console --terminate-existing \
      --device "$DEVICE_UDID" "$BUNDLE_ID" || return 1
  else
    sim_target || return 1
    xcrun simctl spawn "$SIM" log show --style compact --last 2m \
      --predicate "process == \"$APP\"" || return 1
  fi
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
  "")
    go
    ;;
  *)
    echo "Usage: $0 [command]"
    echo "By default build, install and run the .app (IOS_TARGET=sim or device)."
    echo ""
    echo "Optional [command] can be:"
    echo "  run       - only install and run the .app"
    echo "  build     - only build the .app bundle"
    echo "  remove    - uninstall the .app"
    echo "  install   - only install the .app"
    echo "  launch    - only launch the already installed .app"
    echo "  log       - show app log output"
    echo "  clean     - remove the build directory"
    echo ""
    echo "Device build env vars:"
    echo "  IOS_TARGET=device   select a physical device instead of the simulator"
    echo "  CODESIGN_ID=...      signing identity (default: first Apple Development cert)"
    echo "  PROFILE=...          .mobileprovision path (default: newest in ~/Library)"
    echo "  BUNDLE_ID=...        must match the profile's app id unless it is wildcard"
    echo "  DEVICE_UDID=...      target device (default: first paired device)"
    ;;
esac
