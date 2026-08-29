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
