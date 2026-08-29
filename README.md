# ios-native-example

The iOS equivalent of [android-native-example](https://github.com/nickav/android-native-example).

Requires Xcode (or the command line tools) and at least one iOS Simulator runtime:

    xcodebuild -downloadPlatform iOS

Then:

    ./a.sh [command]
    By default build, install and run the .app on the iOS Simulator.

    Optional [command] is:
      run       - only install and run the .app
      build     - only build the .app bundle
      remove    - uninstall the .app from the simulator
      install   - only install the .app on the booted simulator
      launch    - only launch the already installed .app
      log       - show recent app log output
      clean     - remove the build directory

Pick a different simulator by name:

    SIM_DEVICE="iPhone 15 Pro" ./a.sh

Show app logs directly:

```bash
xcrun simctl spawn booted log stream --style compact --predicate 'process == "NativeExample"'
```

## Running on a real device

Same commands, with `IOS_TARGET=device`.
This builds against the `iphoneos` SDK, embeds a provisioning profile, signs with a real certificate, and deploys with `devicectl`.

    IOS_TARGET=device ./a.sh

One-time signing setup:

1. Add an Apple ID in Xcode > Settings > Accounts. A free account allows for 7 days of provisioning.
2. Get a certificate + development provisioning profile. Easiest way to do this is to let Xcode generate them once (any signed build against a throwaway project), which drops an `Apple Development` cert in the keychain and a `.mobileprovision` under `~/Library/MobileDevice/Provisioning Profiles/`. A paid account can instead create both from the Apple Developer portal.
3. If the profile is app-id-specific (free accounts always are), set `BUNDLE_ID` to match it.

Then connect an unlocked iPhone, trust the Mac, and:

    IOS_TARGET=device ./a.sh          # build, install, launch
    IOS_TARGET=device ./a.sh log      # launch attached to the console

Overrides: `CODESIGN_ID`, `PROFILE`, `BUNDLE_ID`, `DEVICE_UDID`.
Defaults are the first Apple Development cert, the newest profile in `~/Library`, and the first paired device.
