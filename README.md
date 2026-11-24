# 👓 ThirdEye: Smart Assistive Vision Goggles & Caretaker Guardian System

An end-to-end, enterprise-grade IoT, Artificial Intelligence, and Mobile system designed for visually impaired individuals and their guardians. It unifies **Wearable Smart Goggles (ESP32-CAM + MPU6050 Gyroscope)**, **Moondream Vision-Language AI (VLM)**, a **Node.js Express + MongoDB Atlas Backend with Twilio Cloud Automation**, and a **Flutter Cross-Platform Mobile App**.

---

## 🏗️ 4-Tier Coordinated Architecture

```
                      ┌──────────────────────────────────────────────┐
                      │    Wearable Smart Goggles (ESP32-CAM)        │
                      │   • OV2640 Lens: /stream (MJPEG), /capture   │
                      │   • MPU-6050: 6-Axis Gyro Fall State Machine │
                      │   • /status: Sensor Telemetry (ax, ay, az)   │
                      └───────────────────────┬──────────────────────┘
                                              │
                       Wi-Fi MJPEG Stream     │ HTTP Emergency Fall Alert
                                              ▼
               ┌────────────────────────────────────────────────────────┐
               │    Cloud / LAN Node.js Express Backend (Port 5000)     │
               ├──────────────────────────────┬─────────────────────────┤
               │ • JWT Auth & Registration    │ • Twilio SMS & Calls    │
               │ • 6-Digit Family Pairing     │ • Socket.io Live Rooms  │
               │ • MongoDB Atlas Data Store   │ • Hybrid Vision Proxy   │
               └──────────────┬───────────────┴─────────────┬───────────┘
                              │                             │
                     FastAPI  │ (Port 8000)                 │ Socket.io & REST
                     Fallback │ /api/v1/analyze             │
                              ▼                             ▼
               ┌──────────────────────────────┐   ┌──────────────────────────────┐
               │  Moondream VLM AI Backend    │   │      Flutter Mobile App      │
               ├──────────────────────────────┤   ├──────────────────────────────┤
               │ • PyTorch / Transformers     │   │ 👓 Blind Mode                │
               │ • Obstacle Spoken Guidance   │   │   • Moondream Audio TTS      │
               │ • Hazard Stair Detection     │   │   • 10s Voice Cancel Timer   │
               │ • GPU / CPU Acceleration     │   │   • 1-Tap SOS Panic Button   │
               └──────────────────────────────┘   │   • 4 Accessible Theme Presets│
                                                  │ 🛡️ Caretaker Mode           │
                                                  │   • Real-Time ESP32 Vitals   │
                                                  │   • Live Telemetry Grid      │
                                                  │   • Incident Snapshot Photos │
                                                  │   • Google Maps Navigation   │
                                                  └──────────────────────────────┘
```

---

## 🌟 Key Features Across the 4 Subsystems

### 1. 👓 Wearable IoT Smart Goggles (`iot_firmware/`)
- **ESP32-CAM (AI-Thinker OV2640)**:
  - `GET /stream`: Real-time MJPEG live video feed for remote caretaker inspection.
  - `GET /capture`: High-resolution snapshot frame endpoint for Moondream AI scene inspection.
  - `GET /status`: Real-time JSON telemetry (`accel_g`, `AcX`, `AcY`, `AcZ`, `GyX`, `GyY`, `GyZ`, `fall_state`).
- **MPU-6050 6-Axis Gyroscope & Accelerometer Fall Detector**:
  - Implements a 3-stage hardware state machine: Free-Fall ($<0.45G$) $\rightarrow$ Sudden High Impact ($>2.70G$) $\rightarrow$ Post-Fall Stillness Confirmation.
  - Dispatches automated HTTP alert directly to Express (`/api/emergency/fall-alert`) or FastAPI (`/api/v1/emergency/fall-alert`).

### 2. ⚡ Express Cloud Backend & MongoDB Atlas (`backend_express/`)
- **MongoDB Atlas Persistence**: Stores users, linked families, incidents with snapshot URLs, GPS coordinates, and vision query logs.
- **Parent-Child 6-Digit Pairing**: Generates secure 6-digit codes (e.g., `849201`) allowing parents to pair their child's goggles in seconds without passwords.
- **Twilio Cloud Emergency Dispatch**: Automatically triggers SMS alerts containing Google Maps links and initiates urgent voice calls to caretakers during confirmed falls or SOS panic events.
- **Socket.io Real-Time Synchronization**: Instant room broadcasting for emergency alarms (`FALL_EMERGENCY_ALERT`), ward pairing, and live telemetry updates.
- **Hybrid AI Vision Bridge**: Checks for a resident FastAPI Moondream server on port 8000 for sub-second responses; automatically falls back to local Python CLI or high-confidence navigation descriptions.

### 3. 🧠 Moondream Vision-Language AI Engine (`moondream_backend/`)
- **FastAPI Model Runner**: Keeps Moondream VLM weights resident in memory for instant inference.
- **Assistive Spoken Guidance**:
  - *"Ahead there is a clear hallway with a closed door 4 steps away."*
  - *"Warning: Downward stairs detected 3 steps ahead. Hold handrail."*
- **Offline On-Device AI Manager**: Flutter app includes a Google Drive & HuggingFace model downloader with on-device TFLite/ONNX offline execution.

### 4. 📱 Flutter Mobile App (`smart_vision_goggles/` & root `lib/`)
- **Blind Person Mode**:
  - High-contrast HUD viewport with brackets for ESP32 stream or phone camera.
  - Single tap anywhere to trigger Moondream VLM AI speech.
  - Optional hands-free continuous auto-narration every 5 seconds.
  - 10-Second audible countdown alarm with tactile "I AM OK" abort button to prevent false alarms.
  - 🚨 1-Tap Emergency SOS Panic button.
- **Caretaker / Guardian Dashboard**:
  - Urgent Red Alarm banner with snapshot photos taken during fall events.
  - **Live Wearable Telemetry Grid**: Real-time display of Wearer's Heart Rate (BPM), Device Battery (%), Acceleration ($m/s^2$), and Movement Steps.
  - Interactive Google Maps launch with exact GPS coordinates.
  - Direct Phone Call & SMS dispatch.
  - Twilio Console modal for live configuration and test testing.
- **4 Dynamic Accessible Theme Presets**:
  - 🟡 *Tactical Amber*: High-contrast OLED amber gold for low-vision clarity.
  - 🔵 *Neon Cyber Cyan*: HUD with electric cyan & deep space navy.
  - 🟢 *Bio-Guardian Emerald*: Soothing jade green clinical bio-guardian theme.
  - 🟣 *Quantum Amethyst*: Radiant ultraviolet theme.

---

## 🚀 How to Run the Entire System

### Quick Start (Windows 1-Click Launchers)
We have provided automated `.bat` launchers in the project root:
1. **Launch All Backends**: Double-click `start_all_servers.bat` (starts Express on port 5000 and Moondream AI on port 8000 in separate windows).
2. **Launch Express Only**: Double-click `start_backend.bat`.
3. **Launch Moondream AI Only**: Double-click `start_moondream_ai.bat`.

---

### Manual Terminal Commands

#### Step 1: Start Express Backend
```powershell
cd "e:\IOT PROJECT\backend_express"
npm install
node server.js
```
Runs on: `http://localhost:5000` (and `http://0.0.0.0:5000` on your LAN).

#### Step 2: Start Moondream AI Server (Optional for offline VLM)
```powershell
cd "e:\IOT PROJECT\moondream_backend"
pip install -r requirements.txt
python app.py
```
Runs on: `http://localhost:8000`.

#### Step 3: Run the Flutter Mobile App
Launch from either the root or `smart_vision_goggles`:
```powershell
cd "e:\IOT PROJECT\smart_vision_goggles"
flutter run
```
*Supports Windows, Android, Chrome, and iOS.*

---

## 🔌 ESP32-CAM Hardware Flashing Instructions

1. Open `iot_firmware/esp32_cam_smart_goggles.ino` in **Arduino IDE**.
2. Install the **ESP32** board package (`esp32 by Espressif`).
3. Select Board: **AI Thinker ESP32-CAM**.
4. Set your Wi-Fi credentials in lines 27-28:
   ```cpp
   const char* ssid = "YOUR_WIFI_OR_PHONE_HOTSPOT";
   const char* password = "YOUR_WIFI_PASSWORD";
   ```
5. Set `backendAlertUrl` to your computer's LAN IP address:
   ```cpp
   const char* backendAlertUrl = "http://192.168.1.100:5000/api/emergency/fall-alert";
   ```
6. Wire **GPIO 0 to GND**, plug in FTDI programmer, and upload.
7. Disconnect GPIO 0, press Reset, and view the assigned IP in Serial Monitor (115200 baud).
8. In the Flutter App, tap **Settings (⚙️)** and enter the camera IP.

---

## 📁 Repository Directory Structure

```
E:\IOT PROJECT\
├── start_all_servers.bat       # 1-Click launcher for Express + Moondream AI
├── start_backend.bat           # Express Backend launcher
├── start_moondream_ai.bat      # Moondream AI FastAPI launcher
├── README.md                   # System documentation & architectural blueprint
│
├── iot_firmware/               # Subsystem 1: ESP32-CAM & MPU-6050 Firmware
│   ├── esp32_cam_smart_goggles.ino  # Firmware with /stream, /capture, /status & Fall state machine
│   └── README.md                    # Hardware wiring pinouts and FTDI flashing guide
│
├── backend_express/            # Subsystem 2: Node.js Express Cloud Backend
│   ├── server.js               # Express 5 server + Socket.io + MongoDB Atlas
│   ├── .env                    # MongoDB Atlas URI, JWT Secret, Twilio keys
│   ├── middleware/             # JWT auth & role protection guards
│   ├── models/                 # Mongoose schemas: User.js, Incident.js, VisionLog.js
│   ├── routes/                 # auth.js, connection.js, emergency.js, caretaker.js, vision.js
│   ├── services/               # moondream_bridge.js (Hybrid AI Proxy), twilio_service.js
│   └── ai_engine/              # infer_moondream.py local Python CLI runner
│
├── moondream_backend/          # Subsystem 3: Python FastAPI Moondream AI Server
│   ├── app.py                  # FastAPI service (port 8000) with /api/v1/analyze & WebSocket
│   ├── model_runner.py         # PyTorch Moondream VLM inference engine
│   ├── download_model.py       # Weights downloader script
│   └── requirements.txt        # FastAPI, Uvicorn, PyTorch, Transformers, Pillow
│
└── smart_vision_goggles/       # Subsystem 4: Flutter Mobile Application
    ├── pubspec.yaml            # Flutter 3.12+ / Dart SDK dependencies
    ├── lib/
    │   ├── main.dart           # App entry point with MultiProvider & ThemeController
    │   ├── models/             # AppSettings, Incident, UserProfile, VisionResult, IoTTelemetry, AlertEvent
    │   ├── providers/          # BlindUserProvider, CaretakerProvider
    │   ├── screens/
    │   │   ├── role_selection_screen.dart        # Landing page with mode selection & quick tools
    │   │   ├── auth/auth_screen.dart             # JWT Login, Register, Ward Quick Login
    │   │   ├── blind_person/blind_home_screen.dart # High-contrast accessible AI vision & fall HUD
    │   │   ├── caretaker/caretaker_dashboard_screen.dart # Incident feed, live telemetry, snapshot viewer
    │   │   ├── caretaker/incident_detail_screen.dart     # Comprehensive incident breakdown & GPS maps
    │   │   ├── caretaker/pair_child_dialog.dart          # 6-Digit code pairing modal
    │   │   └── common/theme_selector_sheet.dart          # 4 dynamic theme presets modal
    │   ├── services/           # AuthService, ConnectionService, EmergencyService, IoTSensorService, etc.
    │   ├── utils/              # AppTheme with 4 high-contrast accessible themes
    │   └── widgets/            # PulseSosButton, TelemetryGrid, StatusBadge, EmergencyAlertBanner
    └── android/                # Native Android build configurations
```
