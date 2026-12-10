#include <Arduino.h>
#include <HTTPClient.h>
#include <WiFi.h>
#include <WiFiClientSecure.h>
#include <esp_camera.h>

#include "secrets.h"

namespace {

constexpr unsigned long kFrameMs = 1000;
constexpr unsigned long kWifiWaitMs = 20000;

bool cameraReady = false;

bool startCamera() {
  camera_config_t config = {};
  config.ledc_channel = LEDC_CHANNEL_0;
  config.ledc_timer = LEDC_TIMER_0;
  config.pin_d0 = 5;
  config.pin_d1 = 18;
  config.pin_d2 = 19;
  config.pin_d3 = 21;
  config.pin_d4 = 36;
  config.pin_d5 = 39;
  config.pin_d6 = 34;
  config.pin_d7 = 35;
  config.pin_xclk = 0;
  config.pin_pclk = 22;
  config.pin_vsync = 25;
  config.pin_href = 23;
  config.pin_sccb_sda = 26;
  config.pin_sccb_scl = 27;
  config.pin_pwdn = 32;
  config.pin_reset = -1;
  config.xclk_freq_hz = 20000000;
  config.pixel_format = PIXFORMAT_JPEG;
  config.frame_size = FRAMESIZE_VGA;
  config.jpeg_quality = 14;
  config.fb_count = 1;
  config.fb_location = CAMERA_FB_IN_PSRAM;
  config.grab_mode = CAMERA_GRAB_LATEST;
  if (esp_camera_init(&config) != ESP_OK) {
    Serial.println("camera init failed");
    return false;
  }
  return true;
}

bool connectWifi() {
  if (WiFi.status() == WL_CONNECTED) return true;
  WiFi.mode(WIFI_STA);
  WiFi.begin(WIFI_SSID, WIFI_PASSWORD);
  const unsigned long started = millis();
  while (WiFi.status() != WL_CONNECTED && millis() - started < kWifiWaitMs) {
    delay(250);
  }
  if (WiFi.status() != WL_CONNECTED) {
    Serial.println("wifi failed");
    return false;
  }
  Serial.println("wifi connected");
  return true;
}

bool uploadFrame(const uint8_t *data, size_t length) {
  WiFiClientSecure client;
  client.setInsecure();
  HTTPClient http;
  const String url = String(SUPABASE_URL) + "/functions/v1/camera-frame";
  if (!http.begin(client, url)) return false;
  http.setTimeout(8000);
  http.addHeader("Content-Type", "image/jpeg");
  http.addHeader("apikey", SUPABASE_ANON_KEY);
  http.addHeader("Authorization", String("Bearer ") + SUPABASE_ANON_KEY);
  http.addHeader("x-camera-key", CAMERA_KEY);
  http.addHeader("x-bed-code", BED_CODE);
  const int status = http.POST(const_cast<uint8_t *>(data), length);
  http.end();
  if (status != 200) {
    Serial.printf("upload %d\n", status);
    return false;
  }
  return true;
}

}  // namespace

void setup() {
  Serial.begin(115200);
  delay(300);
  cameraReady = startCamera();
  connectWifi();
}

void loop() {
  if (!cameraReady) {
    delay(2000);
    cameraReady = startCamera();
    return;
  }
  if (!connectWifi()) {
    delay(2000);
    return;
  }
  camera_fb_t *frame = esp_camera_fb_get();
  if (frame == nullptr) {
    Serial.println("capture failed");
    delay(500);
    return;
  }
  uploadFrame(frame->buf, frame->len);
  esp_camera_fb_return(frame);
  delay(kFrameMs);
}
