#include <Arduino.h>
#include <ESP32Servo.h>
#include <HTTPClient.h>
#include <WiFi.h>
#include <WiFiClientSecure.h>
#include <WebSocketsClient.h>
#include <ArduinoJson.h>
#include <esp_rom_sys.h>
#include <time.h>

#include "secrets.h"

void mark(const char *message) {
  esp_rom_printf("bed: %s\n", message);
}

namespace {

constexpr int kHeadServoPin = 13;
constexpr int kFootServoPin = 14;
constexpr int kHeadUpPin = 33;
constexpr int kHeadDownPin = 27;
constexpr int kFootUpPin = 25;
constexpr int kFootDownPin = 26;

constexpr int kHeadMin = 0;
constexpr int kHeadMax = 75;
constexpr int kFootMin = 0;
constexpr int kFootMax = 45;
constexpr int kButtonStep = 5;

constexpr unsigned long kDebounceMs = 120;
constexpr unsigned long kRepeatMs = 800;
constexpr unsigned long kServoStepMs = 40;
constexpr unsigned long kSeenMs = 8000;
constexpr unsigned long kPhoenixMs = 25000;

constexpr int kServoMinUs = 500;
constexpr int kServoMaxUs = 2400;

struct HeldButton {
  uint8_t pin;
  bool rawDown = false;
  bool down = false;
  unsigned long changedAt = 0;
  unsigned long nextStepAt = 0;
};

HeldButton headUp{kHeadUpPin};
HeldButton headDown{kHeadDownPin};
HeldButton footUp{kFootUpPin};
HeldButton footDown{kFootDownPin};

portMUX_TYPE angleMux = portMUX_INITIALIZER_UNLOCKED;
volatile bool buttonsHeld = false;

Servo headServo;
Servo footServo;
WebSocketsClient socket;
WiFiClientSecure *httpClient = nullptr;

int currentHead = 0;
int currentFoot = 0;
int servoHead = 0;
int servoFoot = 0;
int sentHead = 0;
int sentFoot = 0;
unsigned long lastPublishTry = 0;
unsigned long lastServoStep = 0;
bool servosReady = false;
bool realtimeJoined = false;
unsigned long lastSeenSent = 0;
unsigned long lastPhoenix = 0;
int messageRef = 1;

const char *supabaseHost() {
  const char *url = SUPABASE_URL;
  return strncmp(url, "https://", 8) == 0 ? url + 8 : url;
}

bool wifiReady() {
  if (WiFi.status() == WL_CONNECTED) return true;
  if (strlen(WIFI_SSID) == 0) return false;
  return false;
}

void connectWifi() {
  if (strlen(WIFI_SSID) == 0) {
    Serial.println("Wi-Fi is empty. Fill WIFI_SSID in include/secrets.h");
    return;
  }
  Serial.printf("Connecting to %s\n", WIFI_SSID);
  WiFi.mode(WIFI_STA);
  WiFi.begin(WIFI_SSID, WIFI_PASSWORD);
  const unsigned long started = millis();
  while (WiFi.status() != WL_CONNECTED && millis() - started < 20000) {
    delay(250);
    Serial.print(".");
  }
  Serial.println();
  if (WiFi.status() == WL_CONNECTED) {
    Serial.print("Wi-Fi connected ");
    Serial.println(WiFi.localIP());
    configTime(0, 0, "pool.ntp.org", "time.nist.gov");
  } else {
    Serial.println("Wi-Fi failed");
  }
}

bool clockReady() {
  return time(nullptr) > 1700000000;
}

String isoNow() {
  time_t now = time(nullptr);
  struct tm parts;
  gmtime_r(&now, &parts);
  char buffer[25];
  strftime(buffer, sizeof(buffer), "%Y-%m-%dT%H:%M:%SZ", &parts);
  return String(buffer);
}

void addSupabaseHeaders(HTTPClient &http) {
  http.addHeader("apikey", SUPABASE_ANON_KEY);
  http.addHeader("Authorization", String("Bearer ") + SUPABASE_ANON_KEY);
  http.addHeader("Content-Type", "application/json");
}

String bedUrl() {
  return String(SUPABASE_URL) + "/rest/v1/bed_state?bed_code=eq." + BED_CODE;
}

void writeServos() {
  if (!servosReady) return;
  headServo.write(servoHead);
  footServo.write(servoFoot);
}

void serviceMotion() {
  const unsigned long now = millis();
  if (now - lastServoStep < kServoStepMs) return;
  lastServoStep = now;
  portENTER_CRITICAL(&angleMux);
  const int targetHead = currentHead;
  const int targetFoot = currentFoot;
  portEXIT_CRITICAL(&angleMux);
  bool moved = false;
  if (servoHead < targetHead) {
    servoHead++;
    moved = true;
  } else if (servoHead > targetHead) {
    servoHead--;
    moved = true;
  }
  if (servoFoot < targetFoot) {
    servoFoot++;
    moved = true;
  } else if (servoFoot > targetFoot) {
    servoFoot--;
    moved = true;
  }
  if (moved) writeServos();
}

void attachServos() {
  if (servosReady) return;
  ESP32PWM::allocateTimer(0);
  ESP32PWM::allocateTimer(1);
  headServo.setPeriodHertz(50);
  footServo.setPeriodHertz(50);
  headServo.attach(kHeadServoPin, kServoMinUs, kServoMaxUs);
  footServo.attach(kFootServoPin, kServoMinUs, kServoMaxUs);
  servoHead = currentHead;
  servoFoot = currentFoot;
  servosReady = true;
  writeServos();
  Serial.printf("Servos at head %d foot %d\n", currentHead, currentFoot);
}

bool patchJson(const String &body) {
  if (!wifiReady() || httpClient == nullptr) return false;
  socket.loop();
  HTTPClient http;
  http.setReuse(true);
  http.setTimeout(2000);
  http.setConnectTimeout(3000);
  if (!http.begin(*httpClient, bedUrl())) return false;
  addSupabaseHeaders(http);
  const int code = http.PATCH(body);
  http.end();
  socket.loop();
  if (code < 200 || code >= 300) {
    Serial.printf("Supabase PATCH failed: %d\n", code);
    return false;
  }
  return true;
}

bool publishAngles(int head, int foot) {
  const String body = String("{\"head_angle\":") + head + ",\"foot_angle\":" +
                      foot + "}";
  if (!patchJson(body)) return false;
  Serial.printf("Published head %d foot %d\n", head, foot);
  return true;
}

void publishSeen() {
  if (!clockReady()) return;
  const String body = String("{\"last_seen\":\"") + isoNow() + "\"}";
  patchJson(body);
}

void applyAngles(int head, int foot, bool publish) {
  head = constrain(head, kHeadMin, kHeadMax);
  foot = constrain(foot, kFootMin, kFootMax);
  portENTER_CRITICAL(&angleMux);
  const bool changed = head != currentHead || foot != currentFoot;
  if (changed) {
    currentHead = head;
    currentFoot = foot;
  }
  portEXIT_CRITICAL(&angleMux);
  if (changed && publish) {
    Serial.printf("Button head %d foot %d\n", head, foot);
  }
}

void rememberSent() {
  portENTER_CRITICAL(&angleMux);
  sentHead = currentHead;
  sentFoot = currentFoot;
  portEXIT_CRITICAL(&angleMux);
}

void acceptRemote(int head, int foot) {
  head = constrain(head, kHeadMin, kHeadMax);
  foot = constrain(foot, kFootMin, kFootMax);
  portENTER_CRITICAL(&angleMux);
  const bool dirty = currentHead != sentHead || currentFoot != sentFoot;
  if (dirty && (head != currentHead || foot != currentFoot)) {
    portEXIT_CRITICAL(&angleMux);
    return;
  }
  currentHead = head;
  currentFoot = foot;
  sentHead = head;
  sentFoot = foot;
  portEXIT_CRITICAL(&angleMux);
}

void fetchAngles() {
  if (!wifiReady() || httpClient == nullptr) return;
  HTTPClient http;
  if (!http.begin(*httpClient, bedUrl() + "&select=head_angle,foot_angle")) {
    return;
  }
  http.addHeader("apikey", SUPABASE_ANON_KEY);
  http.addHeader("Authorization", String("Bearer ") + SUPABASE_ANON_KEY);
  const int code = http.GET();
  if (code == 200) {
    JsonDocument doc;
    const DeserializationError error = deserializeJson(doc, http.getString());
    if (!error && doc.is<JsonArray>() && doc.size() > 0) {
      currentHead = constrain(doc[0]["head_angle"] | 0, kHeadMin, kHeadMax);
      currentFoot = constrain(doc[0]["foot_angle"] | 0, kFootMin, kFootMax);
      Serial.printf("Loaded head %d foot %d\n", currentHead, currentFoot);
    }
    rememberSent();
  } else {
    Serial.printf("Supabase GET failed: %d\n", code);
  }
  http.end();
}

void sendJoin() {
  JsonDocument doc;
  doc["topic"] = "realtime:" BED_CODE;
  doc["event"] = "phx_join";
  doc["ref"] = String(messageRef++);
  doc["join_ref"] = doc["ref"];
  JsonObject payload = doc["payload"].to<JsonObject>();
  payload["access_token"] = SUPABASE_ANON_KEY;
  JsonObject config = payload["config"].to<JsonObject>();
  config["private"] = false;
  JsonObject broadcast = config["broadcast"].to<JsonObject>();
  broadcast["ack"] = false;
  broadcast["self"] = false;
  JsonObject presence = config["presence"].to<JsonObject>();
  presence["enabled"] = false;
  JsonObject change = config["postgres_changes"].to<JsonArray>().add<JsonObject>();
  change["event"] = "*";
  change["schema"] = "public";
  change["table"] = "bed_state";
  change["filter"] = String("bed_code=eq.") + BED_CODE;

  String message;
  serializeJson(doc, message);
  socket.sendTXT(message);
  Serial.println("Joining realtime");
}

void sendPhoenixHeartbeat() {
  JsonDocument doc;
  doc["topic"] = "phoenix";
  doc["event"] = "heartbeat";
  doc["payload"].to<JsonObject>();
  doc["ref"] = String(messageRef++);
  String message;
  serializeJson(doc, message);
  socket.sendTXT(message);
}

void handleRealtime(const char *text) {
  JsonDocument doc;
  if (deserializeJson(doc, text)) return;
  const char *event = doc["event"] | "";
  if (strcmp(event, "phx_reply") == 0) {
    const char *status = doc["payload"]["status"] | "";
    Serial.printf("Realtime reply %s\n", status);
    if (strcmp(status, "ok") == 0) realtimeJoined = true;
    return;
  }
  if (strcmp(event, "postgres_changes") != 0 &&
      strcmp(event, "system") != 0) {
    return;
  }

  JsonObject record = doc["payload"]["data"]["record"];
  if (record.isNull()) record = doc["payload"]["record"];
  if (record.isNull() || record["head_angle"].isNull()) return;
  const int head = record["head_angle"] | -1;
  const int foot = record["foot_angle"] | -1;
  if (head < 0 || foot < 0) return;
  acceptRemote(head, foot);
}

void onSocketEvent(WStype_t type, uint8_t *payload, size_t length) {
  switch (type) {
    case WStype_DISCONNECTED:
      realtimeJoined = false;
      Serial.println("Realtime disconnected");
      break;
    case WStype_CONNECTED:
      Serial.println("Realtime socket open");
      sendJoin();
      break;
    case WStype_TEXT:
      handleRealtime(reinterpret_cast<const char *>(payload));
      break;
    default:
      break;
  }
  (void)length;
}

void startRealtime() {
  if (!wifiReady()) return;
  static String path;
  path = String("/realtime/v1/websocket?apikey=") + SUPABASE_ANON_KEY +
         "&vsn=1.0.0";
  socket.beginSSL(supabaseHost(), 443, path.c_str(), "", "");
  socket.onEvent(onSocketEvent);
  socket.setReconnectInterval(5000);
}

bool consumeStep(HeldButton &button) {
  const bool rawDown = digitalRead(button.pin) == LOW;
  const unsigned long now = millis();
  if (rawDown != button.rawDown) {
    button.rawDown = rawDown;
    button.changedAt = now;
  }
  if (now - button.changedAt >= kDebounceMs && button.down != button.rawDown) {
    button.down = button.rawDown;
    if (button.down) {
      button.nextStepAt = now + kRepeatMs;
      return true;
    }
  }
  if (button.down && static_cast<long>(now - button.nextStepAt) >= 0) {
    button.nextStepAt = now + kRepeatMs;
    return true;
  }
  return false;
}

void readButtons() {
  portENTER_CRITICAL(&angleMux);
  const int head = currentHead;
  const int foot = currentFoot;
  portEXIT_CRITICAL(&angleMux);
  const bool raiseHead = consumeStep(headUp);
  const bool lowerHead = consumeStep(headDown);
  if (raiseHead != lowerHead) {
    applyAngles(head + (raiseHead ? kButtonStep : -kButtonStep), foot, true);
  }

  const bool raiseFoot = consumeStep(footUp);
  const bool lowerFoot = consumeStep(footDown);
  if (raiseFoot != lowerFoot) {
    const int steppedHead = raiseHead != lowerHead
                                ? head + (raiseHead ? kButtonStep : -kButtonStep)
                                : head;
    applyAngles(steppedHead,
                foot + (raiseFoot ? kButtonStep : -kButtonStep), true);
  }
  buttonsHeld = headUp.down || headDown.down || footUp.down || footDown.down;
}

void serviceNetwork() {
  if (!wifiReady()) return;
  socket.loop();
  const unsigned long now = millis();
  portENTER_CRITICAL(&angleMux);
  const bool dirty = currentHead != sentHead || currentFoot != sentFoot;
  const int head = currentHead;
  const int foot = currentFoot;
  portEXIT_CRITICAL(&angleMux);
  const bool gestureDone =
      dirty && !buttonsHeld && now - lastPublishTry >= 200;
  const bool heldUpdate = dirty && buttonsHeld && now - lastPublishTry >= 2000;
  if (gestureDone || heldUpdate) {
    lastPublishTry = now;
    if (publishAngles(head, foot)) {
      portENTER_CRITICAL(&angleMux);
      if (currentHead == head && currentFoot == foot) {
        sentHead = head;
        sentFoot = foot;
      }
      portEXIT_CRITICAL(&angleMux);
    }
    return;
  }
  if (realtimeJoined && now - lastPhoenix >= kPhoenixMs) {
    lastPhoenix = now;
    sendPhoenixHeartbeat();
  }
  if (now - lastSeenSent >= kSeenMs) {
    lastSeenSent = now;
    publishSeen();
  }
}

}  // namespace

extern "C" void networkTask(void *) {
  for (;;) {
    serviceNetwork();
    vTaskDelay(pdMS_TO_TICKS(10));
  }
}

static void bootMark() __attribute__((constructor(101)));
static void bootMark() {
  esp_rom_printf("\nbed: image\n");
}

void setup() {
  mark("setup");
  Serial.begin(115200);
  delay(200);
  mark("serial");
  pinMode(kHeadUpPin, INPUT_PULLUP);
  pinMode(kHeadDownPin, INPUT_PULLUP);
  pinMode(kFootUpPin, INPUT_PULLUP);
  pinMode(kFootDownPin, INPUT_PULLUP);

  // Servo power should come from 5V, with its ground tied to the ESP32 ground.
  httpClient = new WiFiClientSecure();
  httpClient->setInsecure();
  httpClient->setHandshakeTimeout(3);
  mark("tls");
  connectWifi();
  mark("wifi");
  fetchAngles();
  attachServos();
  mark("servos");
  startRealtime();
  mark("realtime");
  xTaskCreatePinnedToCore(networkTask, "bed-net", 16384, nullptr, 1, nullptr,
                          0);
}

void loop() {
  serviceMotion();
  readButtons();
  serviceMotion();
  delay(5);
}
