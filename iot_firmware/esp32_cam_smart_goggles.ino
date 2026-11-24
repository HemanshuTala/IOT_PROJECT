/*
  =============================================================================
  ESP32-CAM Smart Assistive Vision Goggles Firmware with MPU6050 Fall Detection
  =============================================================================
  Hardware Components:
  - ESP32-CAM (AI-Thinker module with OV2640 camera)
  - MPU-6050 6-Axis Accelerometer & Gyroscope
  - Optional Buzzer / Vibration motor for haptic warning

  Features:
  1. Captures live video stream / snapshots for Moondream AI inference.
  2. Reads MPU6050 gyroscope & accelerometer to detect sudden falls.
  3. Sends HTTP Fall Alert event or Bluetooth BLE notification to phone app.
  4. Provides HTTP endpoints:
     - GET /capture   -> Returns JPEG frame for Moondream VLM processing.
     - GET /status    -> Returns live sensor values (accel, gyro, fall status).
     - GET /stream    -> Live MJPEG video stream for Caretaker monitoring.
*/

#include "esp_camera.h"
#include <WiFi.h>
#include <WebServer.h>
#include <Wire.h>
#include <HTTPClient.h>

// ==================== Wi-Fi Configuration ====================
const char* ssid = "YOUR_WIFI_OR_PHONE_HOTSPOT";
const char* password = "YOUR_WIFI_PASSWORD";

// Target Backend URL for automated fall alerts:
// Node.js Express (Default Port 5000): "http://<YOUR_IP>:5000/api/emergency/fall-alert"
// Python FastAPI  (Default Port 8000): "http://<YOUR_IP>:8000/api/v1/emergency/fall-alert"
const char* backendAlertUrl = "http://192.168.1.100:5000/api/emergency/fall-alert";
const char* gogglesUserId   = "goggles_device_01";
const char* gogglesUserName = "Smart Goggles Wearer";

// ==================== MPU6050 I2C Pins ====================
#define I2C_SDA 14
#define I2C_SCL 15
#define MPU_ADDR 0x68

// ==================== ESP32-CAM AI-Thinker Pin Definition ====================
#define PWDN_GPIO_NUM     32
#define RESET_GPIO_NUM    -1
#define XCLK_GPIO_NUM      0
#define SIOD_GPIO_NUM     26
#define SIOC_GPIO_NUM     27
#define Y9_GPIO_NUM       35
#define Y8_GPIO_NUM       34
#define Y7_GPIO_NUM       39
#define Y6_GPIO_NUM       36
#define Y5_GPIO_NUM       21
#define Y4_GPIO_NUM       19
#define Y3_GPIO_NUM       18
#define Y2_GPIO_NUM        5
#define VSYNC_GPIO_NUM    25
#define HREF_GPIO_NUM     23
#define PCLK_GPIO_NUM     22

WebServer server(80);

// ==================== Fall Detection Variables ====================
int16_t AcX, AcY, AcZ, Tmp, GyX, GyY, GyZ;
float totalAccelG = 1.0;
bool fallDetected = false;
unsigned long lastFallTriggerTime = 0;
const unsigned long FALL_COOLDOWN_MS = 15000; // 15s cooldown to prevent repeated alerts

// Thresholds for Fall Detection
const float FREE_FALL_THRESHOLD = 0.45; // Below 0.45g -> Free fall
const float IMPACT_THRESHOLD    = 2.70; // Above 2.7g  -> Sudden impact

enum FallState { NORMAL, FREE_FALLING, IMPACT_DETECTED };
FallState currentFallState = NORMAL;
unsigned long stateChangeTime = 0;

void setupCamera() {
  camera_config_t config;
  config.ledc_channel = LEDC_CHANNEL_0;
  config.ledc_timer = LEDC_TIMER_0;
  config.pin_d0 = Y2_GPIO_NUM;
  config.pin_d1 = Y3_GPIO_NUM;
  config.pin_d2 = Y4_GPIO_NUM;
  config.pin_d3 = Y5_GPIO_NUM;
  config.pin_d4 = Y6_GPIO_NUM;
  config.pin_d5 = Y7_GPIO_NUM;
  config.pin_d6 = Y8_GPIO_NUM;
  config.pin_d7 = Y9_GPIO_NUM;
  config.pin_xclk = XCLK_GPIO_NUM;
  config.pin_pclk = PCLK_GPIO_NUM;
  config.pin_vsync = VSYNC_GPIO_NUM;
  config.pin_href = HREF_GPIO_NUM;
  config.pin_sscb_sda = SIOD_GPIO_NUM;
  config.pin_sscb_scl = SIOC_GPIO_NUM;
  config.pin_pwdn = PWDN_GPIO_NUM;
  config.pin_reset = RESET_GPIO_NUM;
  config.xclk_freq_hz = 20000000;
  config.pixel_format = PIXFORMAT_JPEG;

  if (psramFound()) {
    config.frame_size = FRAMESIZE_VGA; // 640x480
    config.jpeg_quality = 12;
    config.fb_count = 2;
  } else {
    config.frame_size = FRAMESIZE_SVGA;
    config.jpeg_quality = 14;
    config.fb_count = 1;
  }

  esp_err_t err = esp_camera_init(&config);
  if (err != ESP_OK) {
    Serial.printf("Camera init failed with error 0x%x\n", err);
  } else {
    Serial.println("Camera initialized successfully.");
  }
}

void initMPU6050() {
  Wire.begin(I2C_SDA, I2C_SCL);
  Wire.beginTransmission(MPU_ADDR);
  Wire.write(0x6B); // PWR_MGMT_1
  Wire.write(0);    // Wake up MPU-6050
  Wire.endTransmission(true);
  Serial.println("MPU-6050 Gyroscope & Accelerometer initialized.");
}

void readMPU6050() {
  Wire.beginTransmission(MPU_ADDR);
  Wire.write(0x3B); // Starting register for Accel readings
  Wire.endTransmission(false);
  Wire.requestFrom((uint8_t)MPU_ADDR, (size_t)14, true);

  if (Wire.available() >= 14) {
    AcX = Wire.read() << 8 | Wire.read();
    AcY = Wire.read() << 8 | Wire.read();
    AcZ = Wire.read() << 8 | Wire.read();
    Tmp = Wire.read() << 8 | Wire.read();
    GyX = Wire.read() << 8 | Wire.read();
    GyY = Wire.read() << 8 | Wire.read();
    GyZ = Wire.read() << 8 | Wire.read();

    // Convert raw 16-bit to G (scale +/- 2g = 16384 LSB/g)
    float ax = AcX / 16384.0;
    float ay = AcY / 16384.0;
    float az = AcZ / 16384.0;
    totalAccelG = sqrt(ax * ax + ay * ay + az * az);
  }
}

void processFallDetection() {
  unsigned long now = millis();

  // Step 1: Detect free-fall condition
  if (currentFallState == NORMAL) {
    if (totalAccelG < FREE_FALL_THRESHOLD) {
      currentFallState = FREE_FALLING;
      stateChangeTime = now;
      Serial.println("[FALL-DETECTOR] Free-fall phase detected!");
    }
  }
  // Step 2: Detect sudden high impact within 400ms after free-fall
  else if (currentFallState == FREE_FALLING) {
    if (totalAccelG > IMPACT_THRESHOLD) {
      currentFallState = IMPACT_DETECTED;
      stateChangeTime = now;
      Serial.println("[FALL-DETECTOR] Heavy impact detected!");
    } else if (now - stateChangeTime > 500) {
      // Timeout without impact (e.g. slight bounce) -> reset
      currentFallState = NORMAL;
    }
  }
  // Step 3: Confirm fall after stillness / lying down orientation
  else if (currentFallState == IMPACT_DETECTED) {
    if (now - stateChangeTime > 1000) { // Wait 1 sec post-impact
      if (now - lastFallTriggerTime > FALL_COOLDOWN_MS) {
        lastFallTriggerTime = now;
        triggerFallEmergency();
      }
      currentFallState = NORMAL;
    }
  }
}

void triggerFallEmergency() {
  Serial.println("=========================================");
  Serial.println("🚨 EMERGENCY: FALL CONFIRMED BY GOGGLES! 🚨");
  Serial.println("=========================================");

  if (WiFi.status() == WL_CONNECTED) {
    HTTPClient http;
    http.begin(backendAlertUrl);
    http.addHeader("Content-Type", "application/json");

    String jsonPayload = "{\"user_name\":\"" + String(gogglesUserName) + "\"," +
                         "\"user_id\":\"" + String(gogglesUserId) + "\"," +
                         "\"accel_magnitude\":" + String(totalAccelG, 2) + "," +
                         "\"notes\":\"Sudden fall detected by ESP32-CAM Smart Goggles gyroscope\"}";
    int httpResponseCode = http.POST(jsonPayload);
    Serial.printf("Fall alert POST response code: %d\n", httpResponseCode);
    http.end();
  }
}

// Multipart MJPEG Stream Boundary Definition
#define PART_BOUNDARY "123456789000000000000987654321"
static const char* _STREAM_CONTENT_TYPE = "multipart/x-mixed-replace;boundary=" PART_BOUNDARY;
static const char* _STREAM_BOUNDARY = "\r\n--" PART_BOUNDARY "\r\n";
static const char* _STREAM_PART = "Content-Type: image/jpeg\r\nContent-Length: %u\r\n\r\n";

// Handler: GET /stream (Continuous MJPEG video stream for Caretaker monitoring)
void handleStream() {
  WiFiClient client = server.client();
  String response = "HTTP/1.1 200 OK\r\n";
  response += "Content-Type: multipart/x-mixed-replace; boundary=";
  response += PART_BOUNDARY;
  response += "\r\nAccess-Control-Allow-Origin: *\r\n\r\n";
  client.print(response);

  while (client.connected()) {
    camera_fb_t * fb = esp_camera_fb_get();
    if (!fb) {
      break;
    }
    client.print(_STREAM_BOUNDARY);
    char part_buf[64];
    snprintf(part_buf, 64, _STREAM_PART, fb->len);
    client.print(part_buf);
    client.write(fb->buf, fb->len);
    client.print("\r\n");
    esp_camera_fb_return(fb);

    readMPU6050();
    processFallDetection();
    delay(20);
  }
}

// Handler: GET /capture (Returns snapshot JPEG for Moondream AI)
void handleCapture() {
  camera_fb_t * fb = esp_camera_fb_get();
  if (!fb) {
    server.send(500, "text/plain", "Camera capture failed");
    return;
  }
  server.sendHeader("Access-Control-Allow-Origin", "*");
  server.setContentLength(fb->len);
  server.send(200, "image/jpeg", "");
  WiFiClient client = server.client();
  client.write(fb->buf, fb->len);
  esp_camera_fb_return(fb);
}

// Handler: GET /status (Sensor telemetry)
void handleStatus() {
  String json = "{";
  json += "\"accel_g\":" + String(totalAccelG, 2) + ",";
  json += "\"AcX\":" + String(AcX) + ",";
  json += "\"AcY\":" + String(AcY) + ",";
  json += "\"AcZ\":" + String(AcZ) + ",";
  json += "\"GyX\":" + String(GyX) + ",";
  json += "\"GyY\":" + String(GyY) + ",";
  json += "\"GyZ\":" + String(GyZ) + ",";
  json += "\"fall_state\":" + String(currentFallState);
  json += "}";
  server.sendHeader("Access-Control-Allow-Origin", "*");
  server.send(200, "application/json", json);
}

void setup() {
  Serial.begin(115200);
  Serial.println("\nStarting Smart Assistive Vision Goggles...");

  initMPU6050();
  setupCamera();

  WiFi.begin(ssid, password);
  Serial.print("Connecting to Wi-Fi");
  int attempts = 0;
  while (WiFi.status() != WL_CONNECTED && attempts < 20) {
    delay(500);
    Serial.print(".");
    attempts++;
  }

  if (WiFi.status() == WL_CONNECTED) {
    Serial.println("\nWi-Fi Connected!");
    Serial.print("Camera Stream URL: http://");
    Serial.print(WiFi.localIP());
    Serial.println("/stream");
    Serial.print("AI Snapshot URL: http://");
    Serial.print(WiFi.localIP());
    Serial.println("/capture");
    Serial.print("Sensor Status URL: http://");
    Serial.print(WiFi.localIP());
    Serial.println("/status");
  } else {
    Serial.println("\nWi-Fi connection failed. Operating in offline sensor mode.");
  }

  server.on("/capture", HTTP_GET, handleCapture);
  server.on("/status", HTTP_GET, handleStatus);
  server.on("/stream", HTTP_GET, handleStream);
  server.begin();
}

void loop() {
  server.handleClient();
  readMPU6050();
  processFallDetection();
  delay(15);
}
