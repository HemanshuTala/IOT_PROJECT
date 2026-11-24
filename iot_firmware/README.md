# IoT Smart Assistive Goggles (ESP32-CAM + MPU6050)

This directory contains the firmware code and hardware wiring for the **Smart Vision Goggles** worn by the visually impaired person.

## Hardware Components
1. **ESP32-CAM (AI-Thinker module with OV2640 lens)**
2. **MPU-6050 (6-axis Accelerometer + Gyroscope Module)**
3. **FTDI USB-to-TTL Programmer** (to flash ESP32-CAM)
4. **LiPo 3.7V Battery or 5V Power Bank** (compact wearable battery)
5. **Eyeglass frame / Safety goggles** (for mounting)

---

## Circuit Connections

| MPU-6050 Pin | ESP32-CAM Pin | Notes |
|---|---|---|
| **VCC** | **3.3V / 5V** | Power supply |
| **GND** | **GND** | Ground |
| **SDA** | **GPIO 14** | I2C Data |
| **SCL** | **GPIO 15** | I2C Clock |

> [!NOTE]
> GPIO 14 and 15 are used because other pins (0, 2, 4, 12, 13) are shared with the camera module, SD card, or boot strapping on the ESP32-CAM.

---

## How It Works With the System

```
[ESP32-CAM on Glasses]
  ├── OV2640 Camera ─── HTTP GET /capture ──> [Flutter App / Moondream AI Backend]
  └── MPU-6050 Gyro  ─── Sudden Impact / Fall ─> HTTP POST /api/v1/emergency/fall-alert
                                                └── Phone App triggers 10s voice cancel
                                                └── If not canceled, alerts Caretaker!
```

---

## Flashing Instructions (Arduino IDE)
1. Install the **esp32** board package in Arduino IDE:
   `https://raw.githubusercontent.com/espressif/arduino-esp32/gh-pages/package_esp32_index.json`
2. Select Board: **AI Thinker ESP32-CAM**
3. Select CPU Frequency: **240MHz (WiFi/BT)**
4. Connect **GPIO 0 to GND** on ESP32-CAM before plugging into USB to enter Flash mode.
5. Hit **Upload**.
6. When done, disconnect GPIO 0 from GND and press the Reset button.
7. Open Serial Monitor (115200 baud) to view the assigned IP address (e.g. `192.168.1.105`).
8. Enter that IP in the Flutter App's IoT Settings!
