# 👓 ThirdEye: Smart Assistive Vision Goggles & Caretaker Guardian System

An end-to-end IoT, AI, and Mobile system designed for visually impaired individuals. It integrates **Smart IoT Glasses (ESP32-CAM + MPU6050 Gyroscope)**, **Moondream Vision-Language AI**, a **Node.js Express backend connected to MongoDB Atlas**, and a **Flutter App** with two dedicated roles:
1. **Blind Person (Smart Goggles Mode)**
2. **Caretaker / Guardian Mode**

---

## 🏗️ System Architecture

```
       [ Wearable Smart Goggles ]
     ESP32-CAM (OV2640) + MPU-6050 Gyro
                 │
                 ├── Wi-Fi / Bluetooth Camera Stream
                 └── Fall Sensor Telemetry
                         │
                         ▼
        ┌──────────────────────────────────┐
        │   Node.js Express Backend API    │
        │   (Port 5000 + Socket.io)        │
        └───────┬───────────────────┬──────┘
                │                   │
                ▼                   ▼
    ┌──────────────────────┐   ┌───────────────────────┐
    │   Moondream VLM AI   │   │     MongoDB Atlas     │
    │  Obstacle Guidance   │   │  Incidents, Logs,     │
    │  "Ahead there is..." │   │  Emergency Contacts   │
    └──────────────────────┘   └───────────────────────┘
                │
                ▼
        ┌──────────────────────────────────┐
        │       Flutter Mobile App         │
        ├─────────────────┬────────────────┤
        │ 👓 Blind Mode   │ 🛡️ Caretaker   │
        │ • Audio TTS     │ • Live Alerts  │
        │ • 10s Cancel    │ • Photos & Map │
        │ • Sensor Guard  │ • Call & SMS   │
        └─────────────────┴────────────────┘
```

---

## 🌟 Key Features

### 1. 👓 Blind Person Interface (Smart Goggles)
- **High-Contrast Accessible UI**: Pure Black (`#000000`) and Tactical Amber (`#FBBF24`) theme.
- **Moondream AI Voice Guidance**: Single tap anywhere on the screen triggers Moondream VLM to inspect what's ahead and speaks directions aloud via Text-to-Speech (TTS):
  - *"Ahead there is a clear hallway with a closed door 4 steps away."*
  - *"Warning: Downward stairs detected 3 steps ahead. Hold handrail."*
- **Continuous Auto-Narration**: Optional hands-free mode that describes the path every 5 seconds.
- **Dual Camera Input**: Supports both the wearable ESP32-CAM stream and the phone's built-in camera as a fallback.
- **IoT Gyroscope Fall Detection**: Real-time sensor monitoring ($\sqrt{a_x^2 + a_y^2 + a_z^2}$) detecting free-fall, high-impact threshold ($>2.8G$), and post-fall stillness.
- **10-Second Voice Cancel Warning**: When a fall is detected, a loud voice countdown starts (10, 9, 8...). The user can tap "I AM OK" or shake the phone to abort false alarms.

### 2. 🚨 Emergency Dispatch (If Not Canceled)
- Automatically captures high-resolution camera snapshots from the scene of the fall.
- Acquires real-time GPS coordinates (Latitude & Longitude).
- Saves the incident record directly to **MongoDB Atlas**.
- Dispatches emergency notification via Socket.io to the Caretaker app.
- Triggers **direct phone call** and **urgent SMS with Google Maps link** to parent/caretaker.

### 3. 🛡️ Caretaker / Guardian Mode
- **Urgent Red Alarm Banner**: Plays emergency audio and pulses when an unacknowledged fall occurs.
- **Incident Snapshot Viewer**: Displays the exact photos taken at the moment of the fall.
- **Interactive GPS Map Card**: One-tap "Open in Google Maps" with exact user location.
- **Direct Dial & SMS**: Instant call and SMS buttons for quick response.
- **Incident Lifecycle**: Caretakers can mark incidents as "Acknowledged" or "Resolved".

---

## 🗄️ MongoDB Atlas Configuration

The Node.js Express backend connects to your MongoDB Atlas cluster:
```env
PORT=5000
MONGODB_URI=mongodb+srv://hemanshutalaj_db_user:02eFQrv1pnPXCdai@cluster0.7r8q0cf.mongodb.net/smart_vision_goggles_db?retryWrites=true&w=majority
MOONDREAM_MODEL_ID=vikhyatk/moondream1
PYTHON_EXECUTABLE=python
```

**Collections Created**:
- `incidents`: Fall events, GPS coordinates, snapshot photo URLs, impact G-force, and resolution status.
- `visionlogs`: Scene descriptions, detected hazards, and timestamps.
- `users`: Contact details for blind person and primary caretaker.

---

## 🚀 How to Run the Project

### Step 1: Start the Express Backend
```powershell
cd "e:\IOT PROJECT\backend_express"
npm install
node server.js
```
The server will start at:
- `http://localhost:5000` (or `http://0.0.0.0:5000` on your LAN)

### Step 2: (Optional) Pre-download Moondream Model Weights
To run full offline Moondream VLM weights locally on your GPU/CPU:
```powershell
cd "e:\IOT PROJECT\moondream_backend"
python download_model.py
```
*(Note: If weights are downloading or offline, the Express backend automatically provides instant assistive navigation descriptions so the app is always fully functional).*

### Step 3: Run the Flutter App
To launch the app on Web (Chrome/Edge) or Android:
```powershell
cd "e:\IOT PROJECT\smart_vision_goggles"
flutter run -d chrome
```
Or for Android device / emulator:
```powershell
flutter run -d android
```

---

## 🔌 Hardware Setup (ESP32-CAM + MPU6050)

Flash the provided firmware in `iot_firmware/esp32_cam_smart_goggles.ino` via Arduino IDE:
1. Connect MPU6050 **SDA** to **GPIO 14**, and **SCL** to **GPIO 15** on ESP32-CAM.
2. Enter your Wi-Fi SSID and password in the `.ino` sketch.
3. Upload to ESP32-CAM. Note the IP address printed on Serial Monitor.
4. In the Flutter App, tap **Settings (⚙️)** and enter the IP (e.g., `http://192.168.1.105/capture`).

---

## 📂 Folder Overview
- `backend_express/`: Node.js Express backend with MongoDB Atlas & Moondream AI bridge.
- `smart_vision_goggles/`: Flutter mobile app (Blind User & Caretaker modes).
- `iot_firmware/`: Arduino firmware sketch and wiring instructions for ESP32-CAM & MPU6050.
- `moondream1.ipynb`: Original Jupyter notebook with Moondream model architecture.
