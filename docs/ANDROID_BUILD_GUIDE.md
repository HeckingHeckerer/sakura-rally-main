# Android build guide

Use Godot 4.7.2 with matching Android export templates. Install an Android SDK and a supported JDK, then set their paths under Editor Settings > Export > Android. JDK 17 is Godot's recommended version. The existing Android Studio JBR is another available local runtime.

Open project.godot in the nested sakura-rally-main directory. Allow ETC2/ASTC texture imports to finish before exporting.

The Android preset uses ARM64 and APK output. Use Export With Debug for initial installation tests. Release exports require a release keystore configured locally. Keep keys and passwords out of Git.

PowerShell install commands use the Android SDK location already configured on this PC.

```powershell
$adb = "$env:LOCALAPPDATA/Android/Sdk/platform-tools/adb.exe"
& $adb devices -l
& $adb install -r "D:/Game Development/GAMES DEVELOPED/Sakura Rally.apk"
```

Authorize USB debugging on the phone. INSTALL_FAILED_INSUFFICIENT_STORAGE requires freeing internal storage. INSTALL_FAILED_UPDATE_INCOMPATIBLE requires resolving the signing-key mismatch while preserving any wanted save data.

Fresh Android launches use Mobile Low at 30 FPS. Under Settings choose Mobile Low/Medium/High, 30/60 FPS and the 3D resolution multiplier. The existing touch overlay appears during driving. The desktop presets and keyboard/gamepad controls remain available on desktop.

For a local debug build on this PC, use the existing preset name.

```powershell
$env:JAVA_HOME = "C:/Program Files/Android/Android Studio/jbr"
$godot = "D:/Game Development/Godot_v4.7.2-stable_win64_console.exe"
& $godot --headless --disable-crash-handler --import
& $godot --headless --disable-crash-handler --export-debug "Sakura Racing" "captures/mobile/SakuraRally.apk"
```

Create captures/mobile first when building from a fresh checkout. Use the APK at that exact path to test this checkpoint. The earlier file in GAMES DEVELOPED is a separate export.

Enable telemetry by temporarily setting the Android preset's Command Line > Extra Args to `-- --performance-log=user://mobile_performance.jsonl`, then export a debug APK. It writes a new log each launch. The double dash passes the logging flag to the game. Remove the extra args for normal play.

With a debuggable build installed, locate the log through `adb shell run-as com.example.sakurarally find . -name mobile_performance.jsonl`, then use `adb shell run-as com.example.sakurarally cat <reported-path>` to read it. Release builds generally do not permit run-as.

For CPU-only desktop initialization diagnostics run `-s res://tools/game/world_profile.gd`. For the full scene with telemetry and without touching player saves run `-s res://tools/game/mobile_runtime.gd -- --performance-log=res://captures/mobile/runtime.jsonl`. Keep renderer results from headless runs out of phone FPS comparisons.

For weaker-device Compatibility experiments, override Rendering > Renderer > Rendering Method's mobile value to gl_compatibility and export a separate APK. Depth reconstruction supports its OpenGL convention, but the resulting water, ink, sky, fog, particles and UI still require visual acceptance on device. Mobile remains the selected Android renderer.

Run release builds for final sustained performance comparisons. The current preset has no release signing key. Supply your key locally before using --export-release, and never commit credentials. Runtime JSON and binary map data must remain included when changing export filters.
