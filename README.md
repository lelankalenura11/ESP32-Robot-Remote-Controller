# ESP32 Robot Remote Controller

A full-stack robotics control system pairing a **landscape Flutter controller HUD** with **custom ESP32 C++ WebSocket firmware** for a dual-motor wheeled robot equipped with a front forklift wedge and a 3-DOF servo arm.

![ESP32 Robot Remote Controller HUD](ControllerPreview.png)

<p align="center">
  <img src="assets/robot_car.jpg" alt="ESP32 Robot Hardware Illustration" width="460" />
</p>

## Architecture & Features

### Flutter Mobile / Desktop HUD (`lib/`)
- **Dual-thumb drive & steering:** Hold Forward/Reverse with one thumb and Left/Right with the other for curved driving (`25%` inner-wheel PWM duty), or hold steering alone to pivot in place. Releasing throttle while holding steering smoothly transitions to a pivot.
- **3-step speed selector:** Instant switching between `Low`, `Medium`, and `High` PWM speed levels.
- **Precision arm & wedge controls:** Drag handles for the front wedge, shoulder, elbow, and gripper with `0.01°` command resolution (`CAP:RC100`), paced every `20 ms`, with per-joint speed and acceleration limits defined in `lib/models/servo_motion.dart`.
- **Safety & lifecycle:** Pressing **Stop** cancels pending moves, sends `D:S`, and issues `HOLD` on capable firmware. Backgrounding the app automatically triggers `stopAll()`.
- **Built-in Simulation mode:** Launches in **Simulation** so the full HUD, motion pacing, and command terminal can be tested without hardware. Switch to **Wi-Fi** (`ws://192.168.4.1:80/ws`) once joined to the robot's AP.
- **Diagnostics & haptics:** Live incoming/outgoing WebSocket terminal drawer and tactile haptic feedback on control events.
- **Backward compatibility:** Supports `CAP:RC100` (`0.01°` + curved drive), `RC10` (`0.1°`), and `LEGACY` (whole-degree, single-direction drive) firmware profiles.

### ESP32 Firmware (`firmware/`)
- **Standalone Soft-AP & Async WebSocket:** Hosts the `ESP32_Robot_Remote` Wi-Fi access point (`192.168.4.1`, endpoint `ws://192.168.4.1:80/ws`) with zero cloud or router dependency.
- **Single-controller ownership lock:** Prevents conflicting commands from multiple simultaneous clients.
- **Non-conflicting PWM:** Drives the L298N motor driver alongside 4 servos using `18-bit` `50 Hz` LEDC channels directly on classic ESP32.
- **Motion engine (`Motion.h`):** Rate- and acceleration-limited servo interpolation, `HOLD`, and staggered `CENTER` homing sequences.
- **Drive watchdog:** Repeats held drive frames every `180 ms` from the app and automatically stops motors after `600 ms` without a drive refresh.
- **Embedded web fallback (`ControllerPage.h`):** Serves a lightweight HTML5 browser controller directly from the ESP32 if the mobile app isn't available.

## Project Structure

```text
ESP32-Robot-Remote-Controller/
├── assets/
│   └── robot_car.jpg                 # Robot hardware illustration
├── firmware/
│   ├── RobotController/              # Modular ESP32 Arduino sketch
│   │   ├── RobotController.ino
│   │   ├── Motion.h
│   │   └── ControllerPage.h
│   ├── RobotControllerFull/          # Single-file standalone ESP32 sketch
│   │   └── RobotControllerFull.ino
│   └── motion_test.cpp               # Desktop C++ motion engine tests
├── lib/
│   ├── models/                       # Protocol commands & servo motion limits
│   ├── providers/                    # State management & command pacing
│   ├── screens/                      # Landscape controller HUD
│   ├── services/                     # Wi-Fi WebSocket, mock sim & haptics
│   ├── theme/                        # HUD theme definitions
│   └── widgets/                      # D-pad, arm/wedge panels, terminal, dialogs
├── test/                             # Flutter widget, WebSocket & motion tests
├── ControllerPreview.png             # Flutter controller HUD screenshot
└── pubspec.yaml
```

## Hardware Pinout & Actuator Limits

Pin assignments and defaults match `firmware/RobotController/RobotController.ino` (classic ESP32):

### L298N Dual Motor Driver

| Motor | Enable (PWM) | IN1 / IN3 | IN2 / IN4 | Notes |
| --- | --- | --- | --- | --- |
| Motor A (Left) | `GPIO 25` | `GPIO 27` | `GPIO 26` | Inside wheel runs at `25%` PWM during curved turns |
| Motor B (Right) | `GPIO 13` | `GPIO 12` | `GPIO 14` | Speed levels (0–255): Low `115`, Medium `175`, High `255` |

### Servos (`50 Hz`, `544–2400 µs` default mapping)

| Joint | Cmd | GPIO | Range | Home / Center | Rate Limit | Notes |
| --- | --- | --- | --- | --- | --- | --- |
| Front Wedge | `S0` | `GPIO 4` | `0°–180°` | `90°` | `90°/s` | Forklift / front wedge |
| Shoulder | `S1` | `GPIO 5` | `0°–90°` | `45°` | `60°/s` | Inverted (`90 - height`); `0°` = bottom, `90°` = top |
| Elbow | `S2` | `GPIO 18` | `0°–90°` | `45°` | `80°/s` | 3-DOF robotic arm |
| Gripper | `S3` | `GPIO 19` | `0°–90°` | `45°` | `90°/s` | 3-DOF robotic arm |

> **Note:** Centering moves at `36°/s` for shoulder and `45°/s` for the other axes. Displayed angles represent the latest commanded target, not closed-loop encoder feedback.

## WebSocket Protocol

Each outgoing command is a single plain-text WebSocket frame with no trailing newline.

| Control / Action | Frame | Description |
| --- | --- | --- |
| Drive cardinal | `D:F`, `D:B`, `D:L`, `D:R` | Forward, reverse, pivot left, pivot right |
| Drive diagonal | `D:FL`, `D:FR`, `D:BL`, `D:BR` | Curved turns (`CAP:RC100` / `RC10`) |
| Drive stop | `D:S` | Stop both drive motors |
| Speed level | `L:1`, `L:2`, `L:3` | Low (`115`), Medium (`175`), High (`255`) |
| Wedge servo | `S0:0` … `S0:180` | Up to 2 decimal places on `CAP:RC100` |
| Arm servos | `S1:0` … `S3:90` | Shoulder uses raw `90 - height` |
| Hold | `HOLD` | Stop drive and freeze active servo interpolation |
| Center | `CENTER` | Board-side staggered centering (used by embedded web page) |
| State sync (rx) | `SYNC:level,w,s,e,g` | Initializes client UI state on connect |
| Capabilities (rx) | `CAP:RC100`, `CAP:HOLD` | Advertises precision and safety support |

## Build, Run & Test

### 1. Flutter Controller App
```bash
flutter pub get
flutter run                # Connected Android/iOS device
flutter run -d windows     # Desktop simulation testing
flutter test               # Run unit, WebSocket & widget tests
```

To connect to hardware: join the `ESP32_Robot_Remote` Wi-Fi network, tap **Simulation**, switch to **Wi-Fi**, and connect to `192.168.4.1:80`.

### 2. ESP32 Firmware
Open either the standalone `firmware/RobotControllerFull/RobotControllerFull.ino` or the modular `firmware/RobotController/RobotController.ino` (with `Motion.h` and `ControllerPage.h` alongside it) in Arduino IDE targeting a classic **ESP32**:
- **Board package:** Arduino-ESP32 `3.x` / `4.x`
- **Libraries:** `ESP32Async/AsyncTCP` `3.6.1`, `ESP32Async/ESPAsyncWebServer` `3.12.1`
- Customize `AP_SSID` and `AP_PASS` in the sketch before flashing.

### 3. C++ Motion Engine Test
```bash
g++ -std=c++17 firmware/motion_test.cpp -o motion_test
./motion_test
```

## Pre-Power Calibration & Safety Checklist

The replacement firmware was reconstructed from the project's GPIO assignments, AP settings, speed levels, and embedded page; **verify locally on your target board before powering actuators**:

1. **Disconnect loads first:** Keep motor power off and remove servo horns/linkages during initial calibration. Verify motor polarity, pin mapping, and servo direction. The default `544–2400 µs` pulse range matches `ESP32Servo` defaults — confirm against your servo datasheet and mechanical limits.
2. **Startup / Center position:** Both boot and **Center** command wedge `90°`, shoulder `45°`, elbow `45°`, and gripper `45°`. Standard hobby servos jump rapidly to their first pulse because shaft position isn't sensed at boot. Park near center before power-off and support the arm mechanically.
3. **Power & timeout check:** Verify adequate servo rail current under load, common ground between logic and power supplies, and linkage clearance. Test the `600 ms` drive command watchdog with the wheels lifted off the bench. Use one controller at a time.
4. **Stop ≠ Power-off:** **Stop** halts drive PWM and freezes target interpolation (`HOLD`), but does not cut servo power or release holding torque.
