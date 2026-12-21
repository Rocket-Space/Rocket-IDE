# Rocket Hot Reload for VSCodroid

Status: integration foundation; physical-device validation is pending.

This defines the workflow for Android Compose projects opened in VSCodroid. It does not convert VSCodroid's own WebView interface to Compose. Hot reload applies to the target application being edited.

## Design constraints

- OpenCode CLI runs in VSCodroid's integrated terminal and edits the workspace normally.
- No MCP server, protocol, dependency, or MCP-based agent bridge is included.
- ADB over Android Wireless debugging is the initial device transport. USB ADB is also valid.
- HotSwan and ytlog are separate reload engines. Do not enable both in one target app until compatibility is proven.
- The target must be a debuggable Android Compose app. An initial build/install/launch is required; supported later edits can be applied to the running process.
- Unsupported edits must use a Gradle rebuild/reinstall/relaunch fallback. Neither engine promises universal live modification.

## Compose HotSwan

Use the upstream CLI and Gradle plugin/runtime, without its IDE MCP integration.

- CLI: hotswan 2.4.x or newer; use a release that includes the setup --apply command.
- CLI host requirements: Java 17+ and Android SDK Platform Tools (adb).
- Apply the upstream HotSwan Gradle plugin to the target Compose project.
- Main loop: hotswan doctor, hotswan setup --apply, hotswan run, then hotswan reload or hotswan watch.
- Device selection: --device SERIAL or ANDROID_SERIAL.
- Screen verification and UI inspection can produce machine-readable results, screenshots, and text reports for an agent.

Resource-value and manifest changes require a restart/rebuild path rather than live reload. Use the upstream restart flow where appropriate.

## Android Compose Hot Reload (ytlog)

Use the upstream Android Gradle plugin and device runtime. No IDE or MCP integration is needed.

- Plugin ID: io.github.ytlog.compose.hot-reload.android.
- Published version verified for this integration baseline: 0.1.0-alpha.2. Recheck compatibility before upgrading.
- Target app: compileSdk >= 37, debug variant minSdk >= 30, arm64-v8a.
- Host: JDK 21 and Android SDK Platform 37. NDK/CMake are needed when building the runtime from source.
- Run: ./gradlew :app:hotRunDebug --auto.
- Manual reload: ./gradlew :app:reload.
- Device selection: ANDROID_SERIAL=SERIAL.

The compatibility matrix is narrower than a generic Android build. Verify the target project's Gradle, AGP, Kotlin, and Compose compiler versions before applying the plugin. VSCodroid's own AGP version does not automatically determine the versions of projects opened inside its workspace.

## Wireless ADB setup

On the Android device:
1. Enable Developer options and Wireless debugging.
2. Choose Pair device with pairing code. Note the pairing address/port and code.
3. In the VSCodroid terminal run: bash scripts/rocket-hot-reload.sh pair HOST:PAIR_PORT. Enter the pairing code.
4. Return to Wireless debugging and note the separate IP address/port for connecting.
5. Run: bash scripts/rocket-hot-reload.sh connect HOST:CONNECT_PORT.
6. Run the devices command and confirm the device state is device, not unauthorized or offline.

Pairing and connection ports are different. They may change after Wi-Fi changes or reboot. The device and host process must be reachable on the same local network. Android 11+ supports wireless debugging without a USB cable.

## Workspace helper

VSCodroid bundles the Rocket Hot Reload workbench extension. Open the Command Palette and search for Rocket Hot Reload to access environment diagnostics, ADB device listing/pairing/connection, HotSwan setup/run/reload/watch, and ytlog run/reload. The extension opens the integrated terminal and executes the commands in the current workspace; it does not install binaries or silently modify target Gradle files. The scripts/rocket-hot-reload.sh dispatcher is also available for direct terminal use.

Examples:
- bash scripts/rocket-hot-reload.sh doctor /path/to/compose-project
- bash scripts/rocket-hot-reload.sh pair 192.168.1.20:37123
- bash scripts/rocket-hot-reload.sh connect 192.168.1.20:42111
- bash scripts/rocket-hot-reload.sh devices
- ANDROID_SERIAL=SERIAL bash scripts/rocket-hot-reload.sh hotswan-run /path/to/compose-project
- bash scripts/rocket-hot-reload.sh hotswan-reload /path/to/compose-project
- bash scripts/rocket-hot-reload.sh ytlog-run /path/to/compose-project
- bash scripts/rocket-hot-reload.sh ytlog-reload /path/to/compose-project

The helper expects the target project to have its own Gradle wrapper. For multi-module projects, pass the appropriate Gradle task as the optional argument to the ytlog commands.

## Validation gates

Do not mark integration complete until all gates pass on a physical ARM64 Android device:
1. VSCodroid terminal executes Java, Gradle wrapper, and ADB.
2. Wireless pairing and connection work from the integrated terminal.
3. HotSwan CLI starts on the Android host environment, detects the project/device, and applies a Compose function-body edit.
4. HotSwan verification reports the changed UI and the screen visibly updates without reinstalling.
5. ytlog builds the sample app and performs a manual reload of a Compose edit on-device.
6. Unsupported changes report failure or trigger the documented restart/reinstall fallback.
7. OpenCode CLI edits a source file and invokes the selected reload command from the same terminal session.
8. No MCP process, dependency, server, or configuration is present.

## Known risks

- HotSwan CLI is documented for macOS/Linux; Android userspace is not guaranteed. Its launcher/runtime and dependencies must be tested inside VSCodroid.
- VSCodroid bundles a private terminal/toolchain environment. ADB installed on the phone does not prove the integrated terminal can access a compatible ADB server or the wireless debugging endpoint.
- ytlog's JDK 21 + API 37 + AGP/Kotlin constraints may require a dedicated debug toolchain for projects using older versions.
- VSCodroid is View/WebView-based. Compose Hot Reload remains an opt-in feature for workspaces containing Compose apps.
