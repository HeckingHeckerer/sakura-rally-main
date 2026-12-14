# LAN multiplayer guide

Install the same build on both devices and connect them to the same Wi-Fi network or phone hotspot.

1. On one device, open Multiplayer and choose Host Game. The default UDP port is 7000.
2. Read the host's local IP address from the lobby.
3. On the other device, open Multiplayer, enter that host address and matching port, then choose Join Game.
4. Wait for both players to appear ready. The host can then choose Start Race.
5. Both devices load Hanami Pass before the countdown. Complete one lap through all checkpoints. Results show both players.

Either Windows or Android can host. The game uses local network connectivity without accounts or external services.

## Connection troubleshooting

Android exports require INTERNET permission, including offline LAN traffic. This project's Android preset enables it.

Allow the Windows game executable through Windows Firewall on your private network when prompted. If an explicit rule is needed, permit inbound UDP on the selected port for that executable. No router port forwarding is needed for devices on the same LAN.

Use the host's Wi-Fi/hotspot IPv4 address. A loopback address such as 127.0.0.1 refers to the device you type it on. VPN or virtual-adapter addresses may be unusable by the other device. Networks with client isolation can prevent peers from communicating.

Use a debug APK for initial device testing. Do not assume a successful loopback run proves phone-to-laptop networking. Test each hosting direction, touch controls, pause/backgrounding, disconnects and a second session after leaving.

## Current build and test commands

The tested Android debug build is captures/lan/SakuraRally-LAN.apk. In PowerShell from the project directory, run the following to install it on an authorized USB-debugging device.

```powershell
& "$env:LOCALAPPDATA/Android/Sdk/platform-tools/adb.exe" install -r "captures/lan/SakuraRally-LAN.apk"
```

On Windows, open project.godot in Godot 4.7.2 and run the project. Keep both devices on the same game revision. The Multiplayer button is beside the existing Settings/Quit controls. With a keyboard, navigate right from Quit to reach it.

For automated local tests, run the bounded multi-process suite from PowerShell.

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tools/multiplayer/run_tests.ps1
```

It uses loopback UDP ports 17000–17002, writes captures/lan logs, and closes its child processes. These test ports are separate from the normal 7000 default. A busy-port test deliberately produces one ENet creation error and verifies the displayed error path.

During a LAN race, Pause opens a menu headed Race continues. Resume returns to driving. Leaving aborts that match, and the remaining host can wait for a new driver. After both drivers finish, Multiplayer Lobby starts another match on the existing connection, while Main menu leaves the session.
