/*
 * Mini Robo Keychain / Desk Companion (PocketPal + Notee Glance)
 * Hardware:
 *   - MCU: ESP32-C3 Super Mini (V1601)
 *   - Display: SH1106 128x64 Monochrome OLED (I2C 0x3C)
 *   - I2C Pins: SDA = GPIO8, SCL = GPIO9
 *   - Button: Tactile switch between GPIO5 and GND (INPUT_PULLUP)
 *
 * Libraries required (install via Arduino Library Manager):
 *   - U8g2 by oliver (U8g2lib.h)
 *
 * Controls (Single Button on GPIO5):
 *   - PocketPal Glance Home:
 *       * Single / Double Click : Cycle top glance card (1 -> 2 -> 3)
 *       * Long Press (700ms)    : Enter Robo Companion modes
 *   - Robo Companion Modes:
 *       * Double Click : Switch Mode (Pet Eyes -> Clock -> Stopwatch ->
 * Pomodoro -> Breathe -> Counter -> Oracle -> Torch)
 *       * Single Click : Mode action
 *       * Long Press   : Secondary mode action
 *
 * USB Serial (115200 baud):
 *   - Send: CARD1|CARD2|CARD3\n (each 1-21 printable ASCII chars, no '|')
 *   - Replies: SAVED or ERROR: ...
 */

#include "types.h"
#include <Arduino.h>
#include <BLEDevice.h>
#include <BLEServer.h>
#include <BLEUtils.h>
#include <Preferences.h>
#include <U8g2lib.h>
#include <Wire.h>
#include <sys/time.h>
#include <time.h>

// Set to 1 (and select Tools -> Partition Scheme -> Huge APP) to enable Wi-Fi
// NTP sync. Kept 0 by default so BLE + all modes fit comfortably in the
// default 1.25MB partition.
#define ENABLE_WIFI_NTP 0
#if ENABLE_WIFI_NTP
#include <WiFi.h>
#include <esp_sntp.h>
#endif

// ============================================================================
// PIN & HARDWARE CONFIGURATION
// ============================================================================
#define SDA_PIN 8
#define SCL_PIN 9
#define BTN_PIN 5
#define OLED_I2C_ADDR 0x3C

// Optional Wi-Fi credentials for automatic NTP time sync.
// Leave empty ("") to run offline using the compile-time clock fallback.
const char *WIFI_SSID = "";
const char *WIFI_PASS = "";

// Timezone offset in seconds (e.g., IST +05:30 = 19800, UTC = 0, EST -05:00 =
// -18000)
const long GMT_OFFSET_SEC = 19800;
const int DAYLIGHT_OFFSET_SEC = 0;

// ============================================================================
// DISPLAY INSTANCE (SH1106 128x64 HW I2C)
// ============================================================================
U8G2_SH1106_128X64_NONAME_F_HW_I2C u8g2(U8G2_R0, /* reset=*/U8X8_PIN_NONE);
static bool oledReady = false;
static unsigned long oledRetryAt = 0;

static bool oledResponds() {
  Wire.beginTransmission(OLED_I2C_ADDR);
  return Wire.endTransmission() == 0;
}

static void serviceOled() {
  if (oledReady || (int32_t)(millis() - oledRetryAt) < 0)
    return;
  if (Wire.begin(SDA_PIN, SCL_PIN, 100000) && oledResponds()) {
    u8g2.setBusClock(100000);
    u8g2.setI2CAddress(OLED_I2C_ADDR * 2);
    u8g2.begin();
    Wire.begin(SDA_PIN, SCL_PIN, 100000);
    oledReady = true;
    Serial.println("OLED responding at 0x3C");
  } else {
    Serial.println(
        "OLED not responding: check SDA GPIO8, SCL GPIO9, 3V3 and GND");
  }
  oledRetryAt = millis() + 5000;
}

// ============================================================================
// APP MODES & STATE
// ============================================================================
AppMode currentMode = MODE_PET;
unsigned long modeToastUntil = 0;

// ============================================================================
// BUTTON HANDLER (Smooth Debounce + Adaptive Double-Tap + Long Press)
// ============================================================================
struct ButtonState {
  bool lastRaw = HIGH;
  bool stableState = HIGH;
  unsigned long lastDebounceTime = 0;
  unsigned long pressStartTime = 0;
  unsigned long lastReleaseTime = 0;
  unsigned long secondTapGap = 0;
  uint8_t clickCount = 0;
  bool longPressFired = false;
  unsigned long adaptiveDoubleClickMs = 380;
} btn;

const unsigned long DEBOUNCE_MS = 15;
const unsigned long MIN_DOUBLE_CLICK_MS = 240;
const unsigned long MAX_DOUBLE_CLICK_MS = 560;
const unsigned long LONG_PRESS_MS = 650;

ButtonEvent pollButton() {
  unsigned long now = millis();
  bool raw = digitalRead(BTN_PIN);

  if (raw != btn.lastRaw) {
    btn.lastDebounceTime = now;
    btn.lastRaw = raw;
  }

  if ((now - btn.lastDebounceTime) > DEBOUNCE_MS) {
    if (raw != btn.stableState) {
      btn.stableState = raw;

      if (btn.stableState == LOW) {
        btn.pressStartTime = now;
        btn.longPressFired = false;
        if (btn.clickCount == 1) {
          btn.secondTapGap = now - btn.lastReleaseTime;
        }
      } else {
        if (!btn.longPressFired) {
          btn.clickCount++;
          btn.lastReleaseTime = now;
          if (btn.clickCount >= 2) {
            btn.clickCount = 0;
            // Adapt double-tap window to this user's natural tapping speed
            unsigned long target =
                (unsigned long)(btn.secondTapGap * 1.45f) + 60;
            if (target < MIN_DOUBLE_CLICK_MS)
              target = MIN_DOUBLE_CLICK_MS;
            if (target > MAX_DOUBLE_CLICK_MS)
              target = MAX_DOUBLE_CLICK_MS;
            btn.adaptiveDoubleClickMs =
                (btn.adaptiveDoubleClickMs * 3 + target) / 4;
            return BTN_DOUBLE_CLICK;
          }
        }
      }
    }
  }

  if (btn.stableState == LOW && !btn.longPressFired) {
    if ((now - btn.pressStartTime) >= LONG_PRESS_MS) {
      btn.longPressFired = true;
      btn.clickCount = 0;
      return BTN_LONG_PRESS;
    }
  }

  if (btn.clickCount == 1 && btn.stableState == HIGH &&
      (now - btn.lastReleaseTime) > btn.adaptiveDoubleClickMs) {
    btn.clickCount = 0;
    return BTN_SINGLE_CLICK;
  }

  return BTN_NONE;
}

// ============================================================================
// TIME & DATE ENGINE (Compile-time fallback + optional non-blocking NTP)
// ============================================================================
bool use24Hour = false;
bool ntpSynced = false;
bool wifiConnecting = false;
unsigned long wifiStartMs = 0;

int monthFromStr(const char *m) {
  const char *months[] = {"Jan", "Feb", "Mar", "Apr", "May", "Jun",
                          "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"};
  for (int i = 0; i < 12; i++) {
    if (strncmp(m, months[i], 3) == 0)
      return i;
  }
  return 0;
}

void initFallbackClock() {
  char mStr[4] = {0};
  int day = 1, year = 2026, hh = 12, mm = 0, ss = 0;
  sscanf(__DATE__, "%3s %d %d", mStr, &day, &year);
  sscanf(__TIME__, "%d:%d:%d", &hh, &mm, &ss);

  struct tm t = {0};
  t.tm_year = year - 1900;
  t.tm_mon = monthFromStr(mStr);
  t.tm_mday = day;
  t.tm_hour = hh;
  t.tm_min = mm;
  t.tm_sec = ss;

  time_t epoch = mktime(&t);
  struct timeval tv = {.tv_sec = epoch, .tv_usec = 0};
  settimeofday(&tv, nullptr);
}

void startNtpSync() {
#if ENABLE_WIFI_NTP
  if (strlen(WIFI_SSID) == 0)
    return;
  WiFi.mode(WIFI_STA);
  WiFi.begin(WIFI_SSID, WIFI_PASS);
  wifiConnecting = true;
  wifiStartMs = millis();
#endif
}

void updateNtpSync() {
#if ENABLE_WIFI_NTP
  if (!wifiConnecting) {
    if (WiFi.status() == WL_CONNECTED &&
        sntp_get_sync_status() == SNTP_SYNC_STATUS_COMPLETED)
      ntpSynced = true;
    return;
  }
  if (WiFi.status() == WL_CONNECTED) {
    configTime(GMT_OFFSET_SEC, DAYLIGHT_OFFSET_SEC, "pool.ntp.org",
               "time.nist.gov");
    ntpSynced = false;
    wifiConnecting = false;
  } else if (millis() - wifiStartMs > 12000) {
    WiFi.disconnect(true);
    WiFi.mode(WIFI_OFF);
    wifiConnecting = false;
  }
#endif
}

// ============================================================================
// STOPWATCH ENGINE
// ============================================================================
struct Stopwatch {
  bool running = false;
  unsigned long startMs = 0;
  unsigned long accumulatedMs = 0;

  unsigned long elapsed() const {
    if (running) {
      return accumulatedMs + (millis() - startMs);
    }
    return accumulatedMs;
  }

  void toggle() {
    if (running) {
      accumulatedMs += (millis() - startMs);
      running = false;
    } else {
      startMs = millis();
      running = true;
    }
  }

  void reset() {
    running = false;
    accumulatedMs = 0;
    startMs = 0;
  }
} sw;

// ============================================================================
// CUTE PET EYES ENGINE
// ============================================================================
const char *emotionNames[EMO_COUNT] = {
    "CHILL",   "YAY!",  "LOVE U", "UWU",    "SHINY!", "HEHE ;)",
    "BLEP :P", "WHOA!", "DIZZY",  "SLEEPY", "MEH...", "GRRR!!"};

struct EyeParams {
  float xOffset;
  float yOffset;
  float width;
  float height;
  float radius;
};

struct PetState {
  Emotion emotion = EMO_NORMAL;
  bool autoCycle = true;
  unsigned long lastEmotionChange = 0;
  unsigned long lastBlink = 0;
  unsigned long blinkStart = 0;
  bool blinking = false;
  unsigned long lastGazeChange = 0;
  float targetGazeX = 0;
  float targetGazeY = 0;
  float gazeX = 0;
  float gazeY = 0;

  float affection = 75.0f;
  float energy = 85.0f;
  unsigned long lastAiTick = 0;
  unsigned long lastInteractionMs = 0;
  uint8_t petCombo = 0;
  unsigned long lastPetMs = 0;

  const char *thoughtText = "";
  unsigned long thoughtUntil = 0;

  EyeParams curL = {0, 0, 32, 34, 8};
  EyeParams curR = {0, 0, 32, 34, 8};
  EyeParams tgtL = {0, 0, 32, 34, 8};
  EyeParams tgtR = {0, 0, 32, 34, 8};
} pet;

void showThought(const char *msg, unsigned long durationMs = 1800) {
  pet.thoughtText = msg;
  pet.thoughtUntil = millis() + durationMs;
}

void drawSafeRBox(int x, int y, int w, int h, int r) {
  if (w < 2 || h < 2)
    return;
  int maxR = min(w, h) / 2;
  if (r > maxR)
    r = maxR;
  if (r < 0)
    r = 0;
  u8g2.drawRBox(x, y, w, h, r);
}

void drawHeart(int cx, int cy, int size) {
  int r = size / 2;
  u8g2.drawDisc(cx - r + 1, cy - r / 2, r);
  u8g2.drawDisc(cx + r - 1, cy - r / 2, r);
  u8g2.drawTriangle(cx - size + 1, cy - r / 4, cx + size - 1, cy - r / 4, cx,
                    cy + size);
}

void setEmotion(Emotion e) {
  pet.emotion = e;
  pet.lastEmotionChange = millis();
  pet.targetGazeX = 0;
  pet.targetGazeY = 0;

  switch (e) {
  case EMO_NORMAL:
    pet.tgtL = {0, 0, 32, 34, 9};
    pet.tgtR = {0, 0, 32, 34, 9};
    break;
  case EMO_HAPPY:
    pet.tgtL = {0, -2, 34, 24, 10};
    pet.tgtR = {0, -2, 34, 24, 10};
    break;
  case EMO_LOVE:
    pet.tgtL = {0, 0, 32, 32, 10};
    pet.tgtR = {0, 0, 32, 32, 10};
    break;
  case EMO_UWU:
    pet.tgtL = {0, 2, 32, 22, 10};
    pet.tgtR = {0, 2, 32, 22, 10};
    break;
  case EMO_STARRY:
    pet.tgtL = {0, -1, 34, 34, 12};
    pet.tgtR = {0, -1, 34, 34, 12};
    break;
  case EMO_WINK:
    pet.tgtL = {0, 0, 32, 34, 9};
    pet.tgtR = {0, 4, 34, 6, 3};
    break;
  case EMO_DERP:
    pet.tgtL = {0, -2, 32, 32, 16};
    pet.tgtR = {0, 2, 30, 30, 15};
    break;
  case EMO_SURPRISED:
    pet.tgtL = {0, -2, 34, 42, 14};
    pet.tgtR = {0, -2, 34, 42, 14};
    break;
  case EMO_DIZZY:
    pet.tgtL = {0, -2, 30, 30, 15};
    pet.tgtR = {0, 2, 24, 24, 12};
    break;
  case EMO_SLEEPY:
    pet.tgtL = {0, 6, 34, 12, 5};
    pet.tgtR = {0, 6, 34, 12, 5};
    break;
  case EMO_GRUMPY:
    pet.tgtL = {0, 2, 34, 22, 6};
    pet.tgtR = {0, 2, 34, 22, 6};
    break;
  case EMO_ANGRY:
    pet.tgtL = {0, 1, 34, 26, 6};
    pet.tgtR = {0, 1, 34, 26, 6};
    break;
  default:
    break;
  }
}

float lerpVal(float a, float b, float t) { return a + (b - a) * t; }

Emotion pickSmartEmotion() {
  time_t nowSec = time(nullptr);
  struct tm tmNow;
  localtime_r(&nowSec, &tmNow);
  int hr = tmNow.tm_hour;

  int weights[EMO_COUNT] = {14, 16, 12, 14, 12, 14, 12, 10, 8, 8, 8, 10};

  if (hr >= 23 || hr < 6) {
    weights[EMO_SLEEPY] = 36;
    weights[EMO_UWU] = 18;
    weights[EMO_GRUMPY] = 12;
    weights[EMO_ANGRY] = 8;
  } else if (hr >= 6 && hr < 10) {
    weights[EMO_HAPPY] = 24;
    weights[EMO_STARRY] = 18;
    weights[EMO_WINK] = 16;
    weights[EMO_DERP] = 14;
    weights[EMO_SURPRISED] = 12;
  } else if (hr >= 10 && hr < 18) {
    weights[EMO_HAPPY] = 18;
    weights[EMO_UWU] = 16;
    weights[EMO_DERP] = 16;
    weights[EMO_STARRY] = 14;
    weights[EMO_WINK] = 14;
    weights[EMO_ANGRY] = 12;
    weights[EMO_GRUMPY] = 10;
    weights[EMO_DIZZY] = 10;
    weights[EMO_SURPRISED] = 10;
  } else {
    weights[EMO_LOVE] = 20;
    weights[EMO_UWU] = 20;
    weights[EMO_HAPPY] = 18;
    weights[EMO_DERP] = 14;
    weights[EMO_WINK] = 14;
    weights[EMO_ANGRY] = 8;
  }

  if (pet.affection < 35.0f) {
    weights[EMO_ANGRY] += 25;
    weights[EMO_GRUMPY] += 20;
  } else if (pet.affection > 80.0f) {
    weights[EMO_LOVE] += 15;
    weights[EMO_UWU] += 15;
    weights[EMO_STARRY] += 12;
  }

  if (pet.energy < 30.0f) {
    weights[EMO_SLEEPY] += 25;
    weights[EMO_DIZZY] += 10;
  }

  for (int i = 0; i < EMO_COUNT; i++) {
    if (weights[i] < 4)
      weights[i] = 4;
  }

  weights[pet.emotion] = 0;

  int total = 0;
  for (int i = 0; i < EMO_COUNT; i++)
    total += weights[i];
  if (total <= 0)
    return EMO_NORMAL;

  int roll = random(0, total);
  int acc = 0;
  for (int i = 0; i < EMO_COUNT; i++) {
    acc += weights[i];
    if (roll < acc)
      return (Emotion)i;
  }
  return EMO_NORMAL;
}

void onPetInteraction() {
  unsigned long now = millis();
  pet.lastInteractionMs = now;

  if (now - pet.lastPetMs < 2000) {
    pet.petCombo++;
  } else {
    pet.petCombo = 1;
  }
  pet.lastPetMs = now;

  pet.affection = min(100.0f, pet.affection + 12.0f);
  pet.energy = min(100.0f, pet.energy + 5.0f);

  pet.curL.height *= 0.55f;
  pet.curR.height *= 0.55f;
  pet.curL.width *= 1.15f;
  pet.curR.width *= 1.15f;

  uint8_t step = (pet.petCombo - 1) % 6;
  if (step == 0) {
    Emotion nextEmo = (Emotion)((pet.emotion + 1) % EMO_COUNT);
    setEmotion(nextEmo);
    showThought(emotionNames[nextEmo], 1300);
  } else if (step == 1) {
    setEmotion(EMO_UWU);
    showThought("UWU~", 1300);
  } else if (step == 2) {
    setEmotion(EMO_DERP);
    showThought("BLEP :P", 1300);
  } else if (step == 3) {
    setEmotion(EMO_STARRY);
    showThought("SHINY!!", 1300);
  } else if (step == 4) {
    setEmotion(EMO_ANGRY);
    showThought("NO POKE!", 1300);
  } else {
    setEmotion(EMO_LOVE);
    showThought("LOVE U!", 1500);
  }
}

void updateAiFeelings() {
  unsigned long now = millis();

  if (now - pet.lastAiTick >= 1000) {
    pet.lastAiTick = now;

    if (now - pet.lastInteractionMs > 60000) {
      pet.affection = max(10.0f, pet.affection - 0.15f);
    }

    if (pet.emotion == EMO_SLEEPY) {
      pet.energy = min(100.0f, pet.energy + 0.6f);
    } else {
      pet.energy = max(15.0f, pet.energy - 0.08f);
    }
  }
}

void updatePet() {
  unsigned long now = millis();
  updateAiFeelings();

  if (pet.autoCycle && (now - pet.lastEmotionChange > 5500)) {
    Emotion nextEmo = pickSmartEmotion();
    setEmotion(nextEmo);

    if (nextEmo == EMO_ANGRY) {
      showThought(random(0, 2) == 0 ? "HMMPH!" : "GRRR!", 1500);
    } else if (nextEmo == EMO_DERP) {
      showThought("BLEP :P", 1500);
    } else if (nextEmo == EMO_UWU) {
      showThought("UWU~", 1500);
    } else if (nextEmo == EMO_STARRY) {
      showThought("SHINY!!", 1500);
    } else if (nextEmo == EMO_SLEEPY) {
      showThought("Zzz...", 1500);
    } else if (nextEmo == EMO_GRUMPY && pet.affection < 40.0f) {
      showThought("MISS U...", 1600);
    } else if (random(0, 4) == 0) {
      const char *quips[4] = {"BEEP BOOP", "SNACK?", "HI FREN!", "PET ME!"};
      showThought(quips[random(0, 4)], 1400);
    }
  }

  if (!pet.blinking &&
      (now - pet.lastBlink > (unsigned long)random(2800, 5200))) {
    pet.blinking = true;
    pet.blinkStart = now;
  }
  if (pet.blinking && (now - pet.blinkStart > 160)) {
    pet.blinking = false;
    pet.lastBlink = now;
  }

  if (now - pet.lastGazeChange > (unsigned long)random(1800, 3800)) {
    pet.lastGazeChange = now;
    if (pet.emotion == EMO_NORMAL || pet.emotion == EMO_SURPRISED) {
      pet.targetGazeX = random(-6, 7);
      pet.targetGazeY = random(-3, 4);
    } else {
      pet.targetGazeX = 0;
      pet.targetGazeY = 0;
    }
  }

  const float speed = 0.25f;
  pet.gazeX = lerpVal(pet.gazeX, pet.targetGazeX, 0.15f);
  pet.gazeY = lerpVal(pet.gazeY, pet.targetGazeY, 0.15f);

  pet.curL.xOffset = lerpVal(pet.curL.xOffset, pet.tgtL.xOffset, speed);
  pet.curL.yOffset = lerpVal(pet.curL.yOffset, pet.tgtL.yOffset, speed);
  pet.curL.width = lerpVal(pet.curL.width, pet.tgtL.width, speed);
  pet.curL.height = lerpVal(pet.curL.height, pet.tgtL.height, speed);
  pet.curL.radius = lerpVal(pet.curL.radius, pet.tgtL.radius, speed);

  pet.curR.xOffset = lerpVal(pet.curR.xOffset, pet.tgtR.xOffset, speed);
  pet.curR.yOffset = lerpVal(pet.curR.yOffset, pet.tgtR.yOffset, speed);
  pet.curR.width = lerpVal(pet.curR.width, pet.tgtR.width, speed);
  pet.curR.height = lerpVal(pet.curR.height, pet.tgtR.height, speed);
  pet.curR.radius = lerpVal(pet.curR.radius, pet.tgtR.radius, speed);
}

void drawSparkle(int cx, int cy, int r) {
  u8g2.drawHLine(cx - r, cy, r * 2 + 1);
  u8g2.drawVLine(cx, cy - r, r * 2 + 1);
}

void drawCheekBlush(int cx, int cy) {
  for (int i = -4; i <= 4; i += 4) {
    u8g2.drawLine(cx + i - 1, cy + 2, cx + i + 1, cy - 1);
  }
}

void drawStarEye(int cx, int cy, int size) {
  u8g2.drawTriangle(cx - size, cy, cx + size, cy, cx, cy - size);
  u8g2.drawTriangle(cx - size, cy, cx + size, cy, cx, cy + size);
  int inner = size / 2 + 2;
  u8g2.drawBox(cx - inner / 2, cy - inner / 2, inner, inner);
}

void drawAngerMark(int x, int y) {
  u8g2.drawLine(x - 3, y - 1, x - 1, y - 3);
  u8g2.drawLine(x + 3, y - 1, x + 1, y - 3);
  u8g2.drawLine(x - 3, y + 1, x - 1, y + 3);
  u8g2.drawLine(x + 3, y + 1, x + 1, y + 3);
}

void renderPet() {
  float breath = sin(millis() * 0.0035f) * 1.5f;
  int shakeX = (pet.emotion == EMO_ANGRY && ((millis() / 70) % 2 == 0)) ? 1 : 0;
  const int leftCX = 38 + (int)pet.gazeX + shakeX;
  const int rightCX = 90 + (int)pet.gazeX + shakeX;
  const int baseCY = 30 + (int)pet.gazeY + (int)breath;

  int lW = (int)pet.curL.width;
  int lH = pet.blinking ? 4 : (int)pet.curL.height;
  int rW = (int)pet.curR.width;
  int rH = pet.blinking ? 4 : (int)pet.curR.height;

  int lX = leftCX + (int)pet.curL.xOffset - lW / 2;
  int lY = baseCY + (int)pet.curL.yOffset - lH / 2;
  int rX = rightCX + (int)pet.curR.xOffset - rW / 2;
  int rY = baseCY + (int)pet.curR.yOffset - rH / 2;

  if (pet.blinking) {
    u8g2.setDrawColor(1);
    drawSafeRBox(lX, lY, lW, 4, 2);
    drawSafeRBox(rX, rY, rW, 4, 2);
  } else if (pet.emotion == EMO_LOVE) {
    u8g2.setDrawColor(1);
    int pulse = (millis() / 280) % 2 == 0 ? 12 : 11;
    drawHeart(leftCX, baseCY - 2, pulse);
    drawHeart(rightCX, baseCY - 2, pulse);
    int spOff = (millis() / 350) % 2;
    drawSparkle(16, 16 - spOff * 2, 2);
    drawSparkle(112, 18 + spOff * 2, 2);
  } else if (pet.emotion == EMO_HAPPY) {
    u8g2.setDrawColor(1);
    drawSafeRBox(lX, lY, lW, lH, (int)pet.curL.radius);
    drawSafeRBox(rX, rY, rW, rH, (int)pet.curR.radius);
    u8g2.setDrawColor(0);
    u8g2.drawDisc(leftCX, lY + lH + 4, 14);
    u8g2.drawDisc(rightCX, rY + rH + 4, 14);
    u8g2.setDrawColor(1);
    if ((millis() / 350) % 2 == 0) {
      drawSparkle(15, 16, 2);
      drawSparkle(113, 16, 2);
    }
  } else if (pet.emotion == EMO_UWU) {
    u8g2.setDrawColor(1);
    drawSafeRBox(lX, lY, lW, lH, (int)pet.curL.radius);
    drawSafeRBox(rX, rY, rW, rH, (int)pet.curR.radius);
    u8g2.setDrawColor(0);
    u8g2.drawDisc(leftCX, lY - 4, 14);
    u8g2.drawDisc(rightCX, rY - 4, 14);
    u8g2.setDrawColor(1);
  } else if (pet.emotion == EMO_STARRY) {
    u8g2.setDrawColor(1);
    int sz = ((millis() / 250) % 2 == 0) ? 15 : 13;
    drawStarEye(leftCX, baseCY - 1, sz);
    drawStarEye(rightCX, baseCY - 1, sz);
    drawSparkle(14, 14, 2);
    drawSparkle(114, 14, 2);
  } else if (pet.emotion == EMO_DERP) {
    u8g2.setDrawColor(1);
    drawSafeRBox(lX, lY, lW, lH, (int)pet.curL.radius);
    drawSafeRBox(rX, rY, rW, rH, (int)pet.curR.radius);
    u8g2.setDrawColor(0);
    u8g2.drawDisc(lX + 9, lY + 9, 5);
    u8g2.drawDisc(rX + rW - 9, rY + rH - 9, 5);
    u8g2.setDrawColor(1);
  } else if (pet.emotion == EMO_DIZZY) {
    u8g2.setDrawColor(1);
    u8g2.drawCircle(leftCX, baseCY - 2, 14);
    u8g2.drawCircle(leftCX, baseCY - 2, 9);
    u8g2.drawDisc(leftCX + (int)(sin(millis() * 0.012f) * 3), baseCY - 2, 3);

    u8g2.drawCircle(rightCX, baseCY + 2, 11);
    u8g2.drawCircle(rightCX, baseCY + 2, 6);
    u8g2.drawDisc(rightCX - (int)(sin(millis() * 0.012f) * 3), baseCY + 2, 2);
  } else {
    u8g2.setDrawColor(1);
    drawSafeRBox(lX, lY, lW, lH, (int)pet.curL.radius);
    drawSafeRBox(rX, rY, rW, rH, (int)pet.curR.radius);

    u8g2.setDrawColor(0);
    if (pet.emotion == EMO_NORMAL || pet.emotion == EMO_SURPRISED) {
      u8g2.drawDisc(lX + 8, lY + 8, 3);
      u8g2.drawDisc(rX + 8, rY + 8, 3);
      u8g2.drawDisc(lX + 13, lY + 13, 1);
      u8g2.drawDisc(rX + 13, rY + 13, 1);
      if (pet.emotion == EMO_SURPRISED) {
        u8g2.setDrawColor(1);
        u8g2.setFont(u8g2_font_6x10_tr);
        u8g2.drawStr(114, 16, "!");
      }
    } else if (pet.emotion == EMO_WINK) {
      u8g2.drawDisc(lX + 8, lY + 8, 3);
      u8g2.drawDisc(lX + 13, lY + 13, 1);
    } else if (pet.emotion == EMO_GRUMPY) {
      u8g2.drawBox(lX - 1, lY - 1, lW + 2, 8);
      u8g2.drawBox(rX - 1, rY - 1, rW + 2, 8);
    } else if (pet.emotion == EMO_ANGRY) {
      u8g2.drawTriangle(lX - 2, lY - 2, lX + lW + 2, lY - 2, lX + lW + 2,
                        lY + 14);
      u8g2.drawTriangle(rX - 2, rY - 2, rX + rW + 2, rY - 2, rX - 2, rY + 14);
      u8g2.setDrawColor(1);
      if ((millis() / 220) % 2 == 0) {
        drawAngerMark(114, 13);
      }
    } else if (pet.emotion == EMO_SLEEPY) {
      u8g2.setDrawColor(1);
      u8g2.setFont(u8g2_font_6x10_tr);
      int zOff = (millis() / 400) % 3;
      u8g2.drawStr(106, 18 - zOff * 3, "z");
      u8g2.drawStr(114, 12 - zOff * 2, "Z");
    }
    u8g2.setDrawColor(1);
  }

  if (pet.emotion == EMO_HAPPY || pet.emotion == EMO_LOVE ||
      pet.emotion == EMO_WINK || pet.emotion == EMO_UWU ||
      pet.emotion == EMO_STARRY) {
    drawCheekBlush(20, 46 + (int)breath);
    drawCheekBlush(108, 46 + (int)breath);
  }

  int my = 50 + (int)breath;
  if (pet.emotion == EMO_HAPPY || pet.emotion == EMO_LOVE ||
      pet.emotion == EMO_UWU || pet.emotion == EMO_STARRY) {
    u8g2.drawPixel(60, my);
    u8g2.drawPixel(61, my + 1);
    u8g2.drawPixel(62, my + 1);
    u8g2.drawPixel(63, my);
    u8g2.drawPixel(64, my);
    u8g2.drawPixel(65, my + 1);
    u8g2.drawPixel(66, my + 1);
    u8g2.drawPixel(67, my);
  } else if (pet.emotion == EMO_DERP || pet.emotion == EMO_WINK) {
    u8g2.drawHLine(59, my, 10);
    u8g2.drawRBox(63, my, 5, 6, 2);
  } else if (pet.emotion == EMO_SURPRISED || pet.emotion == EMO_SLEEPY) {
    u8g2.drawCircle(64, my + 1, 2);
  } else if (pet.emotion == EMO_ANGRY) {
    u8g2.drawLine(59, my + 2, 62, my);
    u8g2.drawLine(62, my, 65, my + 2);
    u8g2.drawLine(65, my + 2, 68, my);
  } else if (pet.emotion == EMO_GRUMPY) {
    u8g2.drawHLine(60, my + 1, 8);
  } else {
    u8g2.drawPixel(61, my);
    u8g2.drawPixel(62, my + 1);
    u8g2.drawPixel(63, my + 1);
    u8g2.drawPixel(64, my + 1);
    u8g2.drawPixel(65, my + 1);
    u8g2.drawPixel(66, my);
  }

  if (pet.autoCycle) {
    u8g2.drawDisc(123, 4, 1);
  }

  if (millis() < pet.thoughtUntil && millis() > modeToastUntil) {
    u8g2.setFont(u8g2_font_5x7_tr);
    int tw = u8g2.getStrWidth(pet.thoughtText) + 10;
    int tx = (128 - tw) / 2;
    u8g2.setDrawColor(1);
    u8g2.drawRBox(tx, 53, tw, 10, 4);
    u8g2.setDrawColor(0);
    u8g2.drawStr(tx + 5, 61, pet.thoughtText);
    u8g2.setDrawColor(1);
  }
}

// ============================================================================
// CLOCK MODE RENDERER
// ============================================================================
void renderClock() {
  time_t nowSec = time(nullptr);
  struct tm tmNow;
  localtime_r(&nowSec, &tmNow);

  int displayHour = tmNow.tm_hour;
  const char *ampm = "";
  if (!use24Hour) {
    ampm = (displayHour >= 12) ? "PM" : "AM";
    displayHour = displayHour % 12;
    if (displayHour == 0)
      displayHour = 12;
  }

  char timeBuf[16];
  const char *sep = ((millis() / 500) % 2 == 0) ? ":" : " ";
  snprintf(timeBuf, sizeof(timeBuf), "%02d%s%02d", displayHour, sep,
           tmNow.tm_min);

  char secBuf[8];
  snprintf(secBuf, sizeof(secBuf), ":%02d", tmNow.tm_sec);

  const char *days[] = {"SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"};
  const char *months[] = {"JAN", "FEB", "MAR", "APR", "MAY", "JUN",
                          "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"};
  char dateBuf[24];
  snprintf(dateBuf, sizeof(dateBuf), "%s %02d %s %04d", days[tmNow.tm_wday % 7],
           tmNow.tm_mday, months[tmNow.tm_mon % 12], tmNow.tm_year + 1900);

  u8g2.setFont(u8g2_font_6x10_tr);
  int dw = u8g2.getStrWidth(dateBuf);
  int pillW = dw + 12;
  int pillX = (128 - pillW) / 2;
  u8g2.setDrawColor(1);
  u8g2.drawRBox(pillX, 1, pillW, 13, 4);
  u8g2.setDrawColor(0);
  u8g2.drawStr(pillX + 6, 11, dateBuf);
  u8g2.setDrawColor(1);

  bool miniBlink = (tmNow.tm_sec % 5 == 0) && ((millis() % 1000) < 180);
  u8g2.drawRFrame(4, 51, 14, 11, 3);
  if (miniBlink) {
    u8g2.drawHLine(7, 56, 3);
    u8g2.drawHLine(12, 56, 3);
  } else {
    u8g2.drawBox(7, 55, 2, 3);
    u8g2.drawBox(13, 55, 2, 3);
  }

  u8g2.setFont(u8g2_font_logisoso24_tn);
  int tw = u8g2.getStrWidth("00:00");
  int timeX = (128 - tw - 24) / 2;
  u8g2.drawStr(timeX, 45, timeBuf);

  u8g2.setFont(u8g2_font_6x10_tr);
  u8g2.drawStr(timeX + tw + 3, 45, secBuf);
  if (!use24Hour) {
    u8g2.drawStr(timeX + tw + 4, 29, ampm);
  } else {
    u8g2.drawStr(timeX + tw + 4, 29, "24H");
  }

  u8g2.setFont(u8g2_font_5x7_tr);
  if (wifiConnecting) {
    u8g2.drawStr(22, 60, "SYNCING...");
  } else if (ntpSynced) {
    u8g2.drawStr(22, 60, "NTP OK");
  } else {
    u8g2.drawStr(22, 60, "1x:12/24H");
  }
  u8g2.drawStr(86, 60, "2x:MODE");
}

// ============================================================================
// STOPWATCH MODE RENDERER
// ============================================================================
void renderStopwatch() {
  unsigned long ms = sw.elapsed();
  unsigned long totalSec = ms / 1000;
  unsigned long mins = totalSec / 60;
  unsigned long secs = totalSec % 60;
  unsigned long cs = (ms % 1000) / 10;

  u8g2.setDrawColor(1);
  u8g2.setFont(u8g2_font_6x10_tr);
  u8g2.drawStr(4, 11, "STOPWATCH");

  const char *statusStr = sw.running ? "RUN" : (ms > 0 ? "PAUSE" : "READY");
  int swW = u8g2.getStrWidth(statusStr) + 8;
  u8g2.drawRBox(124 - swW, 2, swW, 11, 3);
  u8g2.setDrawColor(0);
  u8g2.drawStr(124 - swW + 4, 10, statusStr);
  u8g2.setDrawColor(1);
  u8g2.drawHLine(4, 15, 120);

  char mainBuf[12];
  snprintf(mainBuf, sizeof(mainBuf), "%02lu:%02lu", mins % 100, secs);
  u8g2.setFont(u8g2_font_logisoso24_tn);
  int mw = u8g2.getStrWidth(mainBuf);
  int mainX = (128 - mw - 24) / 2;
  u8g2.drawStr(mainX, 45, mainBuf);

  char csBuf[6];
  snprintf(csBuf, sizeof(csBuf), ".%02lu", cs);
  u8g2.setFont(u8g2_font_logisoso16_tr);
  u8g2.drawStr(mainX + mw + 2, 45, csBuf);

  int barW = map((int)(ms % 1000), 0, 999, 0, 118);
  u8g2.drawRFrame(4, 50, 120, 5, 2);
  if (barW > 2) {
    u8g2.drawRBox(5, 51, barW, 3, 1);
  }

  u8g2.setFont(u8g2_font_5x7_tr);
  u8g2.drawStr(4, 63, "1x:RUN/PAUSE");
  u8g2.drawStr(76, 63, "HOLD:RESET");
}

// ============================================================================
// DESK FEATURE: POMODORO FOCUS TIMER (25m Focus / 5m Break)
// ============================================================================
struct PomodoroTimer {
  static const unsigned long FOCUS_MS = 25UL * 60UL * 1000UL;
  static const unsigned long BREAK_MS = 5UL * 60UL * 1000UL;

  bool running = false;
  bool isBreak = false;
  unsigned long durationMs = FOCUS_MS;
  unsigned long remainingMs = FOCUS_MS;
  unsigned long lastTickMs = 0;
  unsigned int completedSessions = 0;
  bool finishedFlash = false;

  void update() {
    if (!running)
      return;
    unsigned long now = millis();
    unsigned long dt = now - lastTickMs;
    lastTickMs = now;

    if (dt >= remainingMs) {
      remainingMs = 0;
      running = false;
      finishedFlash = true;
      if (!isBreak) {
        completedSessions++;
        isBreak = true;
        durationMs = BREAK_MS;
      } else {
        isBreak = false;
        durationMs = FOCUS_MS;
      }
      remainingMs = durationMs;
    } else {
      remainingMs -= dt;
    }
  }

  void toggle() {
    finishedFlash = false;
    running = !running;
    if (running) {
      lastTickMs = millis();
    }
  }

  void switchAndReset() {
    running = false;
    finishedFlash = false;
    isBreak = !isBreak;
    durationMs = isBreak ? BREAK_MS : FOCUS_MS;
    remainingMs = durationMs;
  }
} pomo;

void renderPomodoro() {
  unsigned long totalSec = (pomo.remainingMs + 999) / 1000;
  unsigned long mins = totalSec / 60;
  unsigned long secs = totalSec % 60;

  u8g2.setDrawColor(1);
  u8g2.setFont(u8g2_font_6x10_tr);
  u8g2.drawStr(4, 11, pomo.isBreak ? "BREAK TIME" : "FOCUS DESK");

  char sessBuf[12];
  snprintf(sessBuf, sizeof(sessBuf), "#%u %s", pomo.completedSessions,
           pomo.running ? "RUN" : "PAUSE");
  int swW = u8g2.getStrWidth(sessBuf);
  u8g2.drawStr(124 - swW, 11, sessBuf);
  u8g2.drawHLine(4, 14, 120);

  char timeBuf[10];
  snprintf(timeBuf, sizeof(timeBuf), "%02lu:%02lu", mins, secs);
  u8g2.setFont(u8g2_font_logisoso24_tn);
  int tw = u8g2.getStrWidth(timeBuf);
  u8g2.drawStr((128 - tw) / 2, 44, timeBuf);

  unsigned long elapsed = pomo.durationMs - pomo.remainingMs;
  int barW = (int)((elapsed * 118UL) / pomo.durationMs);
  u8g2.drawFrame(4, 49, 120, 5);
  if (barW > 0) {
    u8g2.drawBox(5, 50, barW, 3);
  }

  u8g2.setFont(u8g2_font_5x7_tr);
  u8g2.drawStr(4, 63, "1x:RUN/PAUSE");
  u8g2.drawStr(74, 63, "HOLD:PHASE");
}

// ============================================================================
// KEYCHAIN FEATURE: MINI ORACLE (8-BALL & DICE/COIN)
// ============================================================================
struct OracleGame {
  bool diceMode = false;
  bool rolling = false;
  unsigned long rollStartMs = 0;
  int resultIdx = 0;
  int diceVal = 6;
  bool coinHeads = true;

  void triggerRoll() {
    rolling = true;
    rollStartMs = millis();
  }

  void update() {
    if (!rolling)
      return;
    if (millis() - rollStartMs > 650) {
      rolling = false;
      resultIdx = random(0, 8);
      diceVal = random(1, 7);
      coinHeads = random(0, 2) == 0;
    }
  }
} oracle;

void renderOracle() {
  const char *answers[8] = {"YES! DO IT", "DEFINITELY", "MAYBE...",
                            "ASK LATER",  "NOPE!",      "100% SURE",
                            "NAP FIRST",  "GOOD VIBES"};

  u8g2.setDrawColor(1);
  u8g2.setFont(u8g2_font_6x10_tr);
  u8g2.drawStr(4, 11, oracle.diceMode ? "DICE & COIN" : "ASK ROBO");
  u8g2.drawHLine(4, 14, 120);

  if (oracle.rolling) {
    int shakeX = ((millis() / 60) % 2 == 0) ? -2 : 2;
    int shakeY = ((millis() / 90) % 2 == 0) ? -1 : 1;
    u8g2.drawRFrame(14 + shakeX, 20 + shakeY, 100, 28, 8);
    const char *spin = ((millis() / 120) % 2 == 0) ? "ROLLING." : "ROLLING..";
    u8g2.setFont(u8g2_font_logisoso16_tr);
    int w = u8g2.getStrWidth(spin);
    u8g2.drawStr((128 - w) / 2 + shakeX, 40 + shakeY, spin);
  } else if (!oracle.diceMode) {
    const char *ans = answers[oracle.resultIdx];
    u8g2.setFont(u8g2_font_logisoso16_tr);
    int w = u8g2.getStrWidth(ans);
    u8g2.drawRBox(6, 20, 116, 28, 7);
    u8g2.setDrawColor(0);
    u8g2.drawStr((128 - w) / 2, 40, ans);
    u8g2.setDrawColor(1);
  } else {
    char buf[20];
    snprintf(buf, sizeof(buf), "D6:%d  %s", oracle.diceVal,
             oracle.coinHeads ? "HEADS" : "TAILS");
    u8g2.setFont(u8g2_font_logisoso16_tr);
    int w = u8g2.getStrWidth(buf);
    u8g2.drawRBox(6, 20, 116, 28, 7);
    u8g2.setDrawColor(0);
    u8g2.drawStr((128 - w) / 2, 40, buf);
    u8g2.setDrawColor(1);
  }

  u8g2.setFont(u8g2_font_5x7_tr);
  u8g2.drawStr(4, 63, "1x:ROLL");
  u8g2.drawStr(64, 63, "HOLD:8B/DICE");
}

// ============================================================================
// DESK FEATURE: GUIDED BREATHING COACH (Box 4-4-4-4 / Calm 4-7-8)
// ============================================================================
struct BreatheCoach {
  bool calmMode = false;
  bool active = true;
  unsigned long phaseStartMs = 0;

  void toggleActive() {
    active = !active;
    if (active)
      phaseStartMs = millis();
  }

  void switchPattern() {
    calmMode = !calmMode;
    phaseStartMs = millis();
  }
} breathe;

void renderBreathe() {
  u8g2.setDrawColor(1);
  u8g2.setFont(u8g2_font_6x10_tr);
  u8g2.drawStr(4, 11, breathe.calmMode ? "CALM 4-7-8" : "BOX 4-4-4-4");
  u8g2.drawHLine(4, 14, 120);

  int r = 14;
  const char *label = "PAUSED";
  if (breathe.active) {
    unsigned long elapsed = millis() - breathe.phaseStartMs;
    if (!breathe.calmMode) {
      unsigned long t = elapsed % 16000UL;
      if (t < 4000) {
        label = "INHALE";
        r = 6 + (int)((t * 14UL) / 4000UL);
      } else if (t < 8000) {
        label = "HOLD";
        r = 20;
      } else if (t < 12000) {
        label = "EXHALE";
        r = 20 - (int)(((t - 8000) * 14UL) / 4000UL);
      } else {
        label = "REST";
        r = 6;
      }
    } else {
      unsigned long t = elapsed % 19000UL;
      if (t < 4000) {
        label = "INHALE";
        r = 6 + (int)((t * 14UL) / 4000UL);
      } else if (t < 11000) {
        label = "HOLD";
        r = 20;
      } else {
        label = "EXHALE";
        r = 20 - (int)(((t - 11000) * 14UL) / 8000UL);
      }
    }
  }

  u8g2.drawCircle(36, 36, 20);
  u8g2.drawDisc(36, 36, r);

  u8g2.setFont(u8g2_font_logisoso16_tr);
  u8g2.drawStr(66, 42, label);

  u8g2.setFont(u8g2_font_5x7_tr);
  u8g2.drawStr(4, 63, "1x:PAUSE");
  u8g2.drawStr(64, 63, "HOLD:PATTERN");
}

// ============================================================================
// DESK / KEYCHAIN UTILITY: TALLY CLICKER COUNTER
// ============================================================================
struct TallyCounter {
  unsigned int count = 0;
  unsigned int goal = 10;
  unsigned long lastBumpMs = 0;

  void increment() {
    count++;
    lastBumpMs = millis();
  }

  void reset() { count = 0; }
} tally;

void renderCounter() {
  u8g2.setDrawColor(1);
  u8g2.setFont(u8g2_font_6x10_tr);
  u8g2.drawStr(4, 11, "TALLY CLICKER");

  char goalBuf[12];
  snprintf(goalBuf, sizeof(goalBuf), "GOAL:%u", tally.goal);
  int gw = u8g2.getStrWidth(goalBuf);
  u8g2.drawStr(124 - gw, 11, goalBuf);
  u8g2.drawHLine(4, 14, 120);

  int yOff = (millis() - tally.lastBumpMs < 140) ? -3 : 0;

  char numBuf[12];
  snprintf(numBuf, sizeof(numBuf), "%u", tally.count);
  u8g2.setFont(u8g2_font_logisoso24_tn);
  int nw = u8g2.getStrWidth(numBuf);
  u8g2.drawStr((128 - nw) / 2, 43 + yOff, numBuf);

  unsigned int clamped = min(tally.count, tally.goal);
  int barW = (int)((clamped * 118UL) / tally.goal);
  u8g2.drawRFrame(4, 49, 120, 5, 2);
  if (barW > 2) {
    u8g2.drawRBox(5, 50, barW, 3, 1);
  }

  u8g2.setFont(u8g2_font_5x7_tr);
  u8g2.drawStr(4, 63, "1x:+1");
  u8g2.drawStr(76, 63, "HOLD:RESET");
}

// ============================================================================
// KEYCHAIN UTILITY: MINI OLED TORCH / SOS STROBE
// ============================================================================
struct MiniTorch {
  bool sosMode = false;
  uint8_t level = 2;

  void applyContrast() {
    const uint8_t levels[3] = {60, 150, 255};
    if (oledReady)
      u8g2.setContrast(levels[level % 3]);
  }

  void cycleBrightness() {
    level = (level + 1) % 3;
    applyContrast();
  }
} torch;

void renderTorch() {
  bool lit = true;
  if (torch.sosMode) {
    unsigned long m = millis() % 1800;
    lit = (m < 180) || (m > 300 && m < 480) || (m > 600 && m < 780) ||
          (m > 950 && m < 1350);
  }

  if (lit) {
    u8g2.setDrawColor(1);
    u8g2.drawBox(0, 0, 128, 64);
    u8g2.setDrawColor(0);
    u8g2.setFont(u8g2_font_5x7_tr);
    u8g2.drawStr(4, 10, torch.sosMode ? "SOS STROBE" : "TORCH ON");
    u8g2.drawStr(4, 61, "1x:SOS  HOLD:DIM  2x:EXIT");
    u8g2.setDrawColor(1);
  } else {
    u8g2.setDrawColor(1);
    u8g2.setFont(u8g2_font_5x7_tr);
    u8g2.drawStr(4, 10, "SOS STROBE");
    u8g2.drawStr(4, 61, "1x:SOLID  HOLD:DIM  2x:EXIT");
  }
}

bool flippedScreen = false;

// ============================================================================
// AUTO-DIM POWER SAVER (DESK & KEYCHAIN)
// ============================================================================
unsigned long lastActivityMs = 0;
bool isDimmed = false;

bool autoDimEnabled = false;

void wakeDisplay() {
  lastActivityMs = millis();
  isDimmed = false;
  if (oledReady) {
    u8g2.setPowerSave(0);
    u8g2.setContrast(255);
  }
}

void updateAutoDim() {
  if (!autoDimEnabled)
    return;
  unsigned long timeoutMs = 15000UL;
  if (!isDimmed && (millis() - lastActivityMs > timeoutMs)) {
    isDimmed = true;
    if (oledReady) {
      u8g2.setContrast(20);
    }
  }
}

// ============================================================================
// MODE TOAST OVERLAY
// ============================================================================
void renderModeToast() {
  if (millis() > modeToastUntil)
    return;
  const char *label = "";
  if (currentMode == MODE_PET)
    label = "PET MODE";
  else if (currentMode == MODE_GLANCE)
    label = "NOTEE GLANCE";
  else if (currentMode == MODE_DECK)
    label = "CUE DECK";
  else if (currentMode == MODE_CLOCK)
    label = "TIME & DATE";
  else if (currentMode == MODE_STOPWATCH)
    label = "STOPWATCH";
  else if (currentMode == MODE_POMODORO)
    label = "POMODORO";
  else if (currentMode == MODE_BREATHE)
    label = "BREATHE";
  else if (currentMode == MODE_COUNTER)
    label = "TALLY +1";
  else if (currentMode == MODE_ORACLE)
    label = "ASK ROBO";
  else if (currentMode == MODE_TORCH)
    label = "MINI TORCH";

  u8g2.setFont(u8g2_font_5x7_tr);
  int w = u8g2.getStrWidth(label) + 12;
  int boxW = max(w, 76);
  int x = (128 - boxW) / 2;

  u8g2.setDrawColor(1);
  u8g2.drawRBox(x, 47, boxW, 16, 5);
  u8g2.setDrawColor(0);
  int lw = u8g2.getStrWidth(label);
  u8g2.drawStr((128 - lw) / 2, 55, label);

  int dotsStartX = 64 - ((MODE_COUNT - 1) * 6) / 2;
  for (int i = 0; i < MODE_COUNT; i++) {
    int dx = dotsStartX + i * 6;
    if (i == (int)currentMode) {
      u8g2.drawDisc(dx, 59, 2);
    } else {
      u8g2.drawPixel(dx, 59);
    }
  }
  u8g2.setDrawColor(1);
}

// ============================================================================
// NOTEE GLANCE & CUE DECK (FLASH PERSISTENCE + BLE / SERIAL SYNC)
// ============================================================================
#define MAX_CARDS 8
Preferences storage;
bool storageReady = false;

uint8_t glanceIndex = 0;
uint8_t glanceCount = 2;
char glanceCards[MAX_CARDS][22] = {
    "WAITING FOR SYNC", "OPEN NOTEE APP", "", "", "", "", "", ""};

uint8_t deckIndex = 0;
uint8_t deckCount = 2;
char pocketHeader[17] = "NOTEE GLANCE";
char deckTitle[22] = "";
bool hasDeckTitle = false;
char deckCards[MAX_CARDS][22] = {
    "NO DECK ITEMS", "ADD IN NOTEE APP", "", "", "", "", "", ""};

#define NOTEE_BLE_SERVICE_UUID "4fafc201-1fb5-459e-8fcc-c5c9c331914b"
#define NOTEE_BLE_CHAR_UUID "beb5483e-36e1-4688-b7f5-ea07361b26a8"

#define BLE_QUEUE_SIZE 6
static char bleQueue[BLE_QUEUE_SIZE][210] = {};
static volatile uint8_t bleHead = 0;
static volatile uint8_t bleTail = 0;

void saveGlanceToNvs() {
  if (!storageReady)
    return;
  storage.putUChar("gCount", glanceCount);
  storage.putBytes("gCards", glanceCards, sizeof(glanceCards));
}

void saveDeckToNvs() {
  if (!storageReady)
    return;
  storage.putString("deckTitle", deckTitle);
  storage.putUChar("cardCount", deckCount);
  storage.putBytes("cards", deckCards, sizeof(deckCards));
}

void processCommandLine(const char *line, bool bad) {
  if (!bad && (strcmp(line, "DIM:ON") == 0 || strcmp(line, "DIM:OFF") == 0)) {
    autoDimEnabled = (strcmp(line, "DIM:ON") == 0);
    if (storageReady)
      storage.putBool("autodim", autoDimEnabled);
    wakeDisplay();
    Serial.println("SAVED");
    return;
  }
  if (!bad && strncmp(line, "HDR:", 4) == 0 && strlen(line + 4) > 0 &&
      strlen(line + 4) < sizeof(pocketHeader)) {
    strncpy(pocketHeader, line + 4, sizeof(pocketHeader) - 1);
    pocketHeader[sizeof(pocketHeader) - 1] = 0;
    if (storageReady)
      storage.putString("header", pocketHeader);
    wakeDisplay();
    Serial.println("SAVED");
    return;
  }
  if (!bad && strncmp(line, "DECK:", 5) == 0) {
    const char *p = line + 5;
    char nextTitle[22] = {};
    unsigned tcol = 0;
    while (*p && *p != '|') {
      if (tcol < 21)
        nextTitle[tcol++] = *p;
      ++p;
    }
    if (*p == '|')
      ++p;

    char nextCards[MAX_CARDS][22] = {};
    uint8_t nextCount = 0;
    unsigned col = 0;
    while (*p && nextCount < MAX_CARDS) {
      if (*p == '|') {
        if (col > 0) {
          ++nextCount;
          col = 0;
        }
      } else if (col < 21) {
        nextCards[nextCount][col++] = *p;
      }
      ++p;
    }
    if (col > 0 && nextCount < MAX_CARDS) {
      ++nextCount;
    }

    if (nextCount == 0 && strlen(nextTitle) == 0) {
      Serial.println("ERROR: empty deck");
      return;
    }
    strncpy(deckTitle, nextTitle, sizeof(deckTitle) - 1);
    deckTitle[sizeof(deckTitle) - 1] = 0;
    hasDeckTitle = strlen(deckTitle) > 0;
    deckCount = nextCount;
    memcpy(deckCards, nextCards, sizeof(deckCards));
    saveDeckToNvs();
    currentMode = MODE_DECK;
    deckIndex = 0;
    modeToastUntil = millis() + 1200;
    wakeDisplay();
    Serial.println("SAVED");
    return;
  }

  char next[MAX_CARDS][22] = {};
  unsigned row = 0, col = 0;
  size_t len = strlen(line);
  for (size_t i = 0; !bad && i < len; ++i) {
    if (line[i] == '|') {
      if (row >= MAX_CARDS - 1)
        bad = true;
      else {
        ++row;
        col = 0;
      }
    } else if (col >= 21)
      bad = true;
    else
      next[row][col++] = line[i];
  }
  if (!bad && strlen(next[0]) > 0) {
    uint8_t cnt = 0;
    for (int r = 0; r < MAX_CARDS; ++r) {
      if (strlen(next[r]) > 0)
        cnt = r + 1;
    }
    glanceCount = cnt;
    memcpy(glanceCards, next, sizeof(glanceCards));
    saveGlanceToNvs();
    currentMode = MODE_GLANCE;
    glanceIndex = 0;
    modeToastUntil = millis() + 1200;
    wakeDisplay();
    Serial.println("SAVED");
  } else {
    Serial.println("ERROR: send 1-8 ASCII cards (0-21 chars each, card 1 "
                   "required) separated by |");
  }
}

class NoteeBleServerCallbacks : public BLEServerCallbacks {
  void onDisconnect(BLEServer *pServer) override {
    BLEDevice::startAdvertising();
  }
};

class NoteeBleCharCallbacks : public BLECharacteristicCallbacks {
  void onWrite(BLECharacteristic *pCharacteristic) override {
    String val = pCharacteristic->getValue();
    if (val.length() == 0)
      return;
    uint8_t nextHead = (bleHead + 1) % BLE_QUEUE_SIZE;
    if (nextHead == bleTail)
      return; // queue full
    size_t n = min((size_t)val.length(), (size_t)209);
    size_t j = 0;
    for (size_t i = 0; i < n; ++i) {
      char c = val[i];
      if (c == '\r' || c == '\n')
        continue;
      if (c >= 32 && c <= 126)
        bleQueue[bleHead][j++] = c;
    }
    bleQueue[bleHead][j] = 0;
    if (j > 0)
      bleHead = nextHead;
  }
};

void initNoteeBle() {
  BLEDevice::init("Notee Cue");
  BLEServer *pServer = BLEDevice::createServer();
  pServer->setCallbacks(new NoteeBleServerCallbacks());
  BLEService *pService = pServer->createService(NOTEE_BLE_SERVICE_UUID);
  BLECharacteristic *pChar = pService->createCharacteristic(
      NOTEE_BLE_CHAR_UUID,
      BLECharacteristic::PROPERTY_READ | BLECharacteristic::PROPERTY_WRITE);
  pChar->setCallbacks(new NoteeBleCharCallbacks());
  pService->start();
  BLEAdvertising *pAdvertising = BLEDevice::getAdvertising();
  pAdvertising->addServiceUUID(NOTEE_BLE_SERVICE_UUID);
  pAdvertising->setScanResponse(true);
  BLEDevice::startAdvertising();
}

void receiveCards() {
  while (bleTail != bleHead) {
    processCommandLine(bleQueue[bleTail], false);
    bleTail = (bleTail + 1) % BLE_QUEUE_SIZE;
  }
  static char line[210];
  static unsigned len = 0;
  static bool bad = false;
  for (int budget = 220; budget && Serial.available(); --budget) {
    int c = Serial.read();
    if (c == '\r')
      continue;
    if (c != '\n') {
      if (c < 32 || c > 126 || len >= sizeof(line) - 1)
        bad = true;
      else
        line[len++] = c;
      continue;
    }
    line[len] = 0;
    processCommandLine(line, bad);
    len = 0;
    bad = false;
  }
}

void drawPocketHeaderBar(const char *headerText) {
  u8g2.setDrawColor(1);
  u8g2.setFont(u8g2_font_5x7_tr);
  u8g2.drawStr(2, 9, headerText);

  bool miniBlink = ((millis() / 3200) % 2 == 0) && ((millis() % 3200) < 150);
  if (miniBlink) {
    u8g2.drawHLine(108, 6, 5);
    u8g2.drawHLine(117, 6, 5);
  } else {
    u8g2.drawRBox(108, 2, 5, 7, 2);
    u8g2.drawRBox(117, 2, 5, 7, 2);
  }
  u8g2.drawHLine(2, 12, 124);
}

void renderGlance() {
  drawPocketHeaderBar("NOTEE GLANCE");

  if (glanceCount > 0) {
    uint8_t visible = min((uint8_t)3, glanceCount);
    for (uint8_t offset = 0; offset < visible; ++offset) {
      uint8_t idx = (glanceIndex + offset) % glanceCount;
      int y = 26 + offset * 13;
      u8g2.setFont(u8g2_font_6x10_tr);
      if (offset == 0) {
        u8g2.setDrawColor(1);
        u8g2.drawRBox(1, y - 10, 126, 12, 2);
        u8g2.setDrawColor(0);
        u8g2.drawStr(4, y - 1, glanceCards[idx]);
        u8g2.setDrawColor(1);
      } else {
        u8g2.drawStr(4, y, glanceCards[idx]);
      }
    }
  }
  u8g2.setFont(u8g2_font_5x7_tr);
  u8g2.drawStr(2, 63, "1x:NEXT    2x:MENU");
}

void renderDeck() {
  drawPocketHeaderBar("CUE DECK");

  if (hasDeckTitle) {
    // Fixed deck title at top, followed by up to 2 cycling items
    u8g2.setFont(u8g2_font_6x10_tr);
    u8g2.drawStr(4, 24, deckTitle);
    u8g2.drawHLine(4, 26, 120);

    uint8_t visible = min((uint8_t)2, deckCount);
    for (uint8_t offset = 0; offset < visible; ++offset) {
      uint8_t idx = (deckIndex + offset) % deckCount;
      int y = 39 + offset * 13;
      if (offset == 0) {
        u8g2.setDrawColor(1);
        u8g2.drawRBox(1, y - 10, 126, 12, 2);
        u8g2.setDrawColor(0);
        u8g2.drawStr(4, y - 1, deckCards[idx]);
        u8g2.setDrawColor(1);
      } else {
        u8g2.drawStr(4, y, deckCards[idx]);
      }
    }
  } else if (deckCount > 0) {
    uint8_t visible = min((uint8_t)3, deckCount);
    for (uint8_t offset = 0; offset < visible; ++offset) {
      uint8_t idx = (deckIndex + offset) % deckCount;
      int y = 26 + offset * 13;
      u8g2.setFont(u8g2_font_6x10_tr);
      if (offset == 0) {
        u8g2.setDrawColor(1);
        u8g2.drawRBox(1, y - 10, 126, 12, 2);
        u8g2.setDrawColor(0);
        u8g2.drawStr(4, y - 1, deckCards[idx]);
        u8g2.setDrawColor(1);
      } else {
        u8g2.drawStr(4, y, deckCards[idx]);
      }
    }
  }
  u8g2.setFont(u8g2_font_5x7_tr);
  u8g2.drawStr(2, 63, "1x:NEXT    2x:MENU");
}

// ============================================================================
// BOOT SPLASH: NOTEE LOGO ANIMATION
// ============================================================================
void playNoteeBootAnimation() {
  if (!oledReady || !oledResponds())
    return;

  const unsigned long totalMs = 1600;
  unsigned long startMs = millis();

  while (millis() - startMs < totalMs) {
    unsigned long elapsed = millis() - startMs;
    float p = (float)elapsed / (float)totalMs;
    if (p > 1.0f)
      p = 1.0f;

    u8g2.clearBuffer();
    u8g2.setDrawColor(1);

    // Animated rounded Notee badge expanding into place
    int boxSize = (elapsed < 350) ? (int)(8 + 20 * (elapsed / 350.0f)) : 28;
    int bx = 26 - boxSize / 2;
    int by = 28 - boxSize / 2;
    u8g2.drawRBox(bx, by, boxSize, boxSize, 6);

    if (elapsed >= 250) {
      u8g2.setDrawColor(0);
      // C-bracket + checkmark + 2 vertical pill eyes inside the Notee Cue badge
      u8g2.drawHLine(bx + 7, by + 6, 9);
      u8g2.drawHLine(bx + 7, by + 7, 9);
      u8g2.drawVLine(bx + 6, by + 7, 14);
      u8g2.drawVLine(bx + 7, by + 7, 14);
      u8g2.drawHLine(bx + 7, by + 20, 7);
      u8g2.drawHLine(bx + 7, by + 21, 7);
      // Checkmark
      u8g2.drawLine(bx + 10, by + 13, bx + 13, by + 16);
      u8g2.drawLine(bx + 10, by + 14, bx + 13, by + 17);
      u8g2.drawLine(bx + 13, by + 16, bx + 21, by + 7);
      u8g2.drawLine(bx + 13, by + 17, bx + 21, by + 8);
      // Two pill eyes at bottom-right
      u8g2.drawRBox(bx + 16, by + 17, 3, 5, 1);
      u8g2.drawRBox(bx + 20, by + 17, 3, 5, 1);
      u8g2.setDrawColor(1);
    }

    // "NOTEE" wordmark + "CUE" subtitle
    if (elapsed >= 300) {
      u8g2.setFont(u8g2_font_logisoso16_tr);
      u8g2.drawStr(46, 30, "NOTEE");
      u8g2.setFont(u8g2_font_5x7_tr);
      u8g2.drawStr(47, 40, "CUE");
    }

    // Smooth progress bar along bottom
    int barW = (int)(p * 88.0f);
    u8g2.drawRFrame(20, 50, 88, 5, 2);
    if (barW > 2) {
      u8g2.drawRBox(21, 51, barW - 2, 3, 1);
    }

    u8g2.sendBuffer();
    delay(25);
  }
}

// ============================================================================
// SETUP & LOOP
// ============================================================================
void setup() {
  Serial.begin(115200);
  storageReady = storage.begin("pocketpal", false);
  if (storageReady) {
    autoDimEnabled = storage.getBool("autodim", false);
    String savedHdr = storage.getString("header", "NOTEE GLANCE");
    strncpy(pocketHeader, savedHdr.c_str(), sizeof(pocketHeader) - 1);
    pocketHeader[sizeof(pocketHeader) - 1] = 0;
    uint8_t savedGCount = storage.getUChar("gCount", 0);
    if (savedGCount > 0 && savedGCount <= MAX_CARDS &&
        storage.getBytesLength("gCards") == sizeof(glanceCards)) {
      glanceCount = savedGCount;
      storage.getBytes("gCards", glanceCards, sizeof(glanceCards));
      for (auto &row : glanceCards)
        row[21] = 0;
    }
    String savedDeck = storage.getString("deckTitle", "");
    strncpy(deckTitle, savedDeck.c_str(), sizeof(deckTitle) - 1);
    deckTitle[sizeof(deckTitle) - 1] = 0;
    hasDeckTitle = strlen(deckTitle) > 0;
    uint8_t savedCount = storage.getUChar("cardCount", 0);
    if (savedCount > 0 && savedCount <= MAX_CARDS &&
        storage.getBytesLength("cards") == sizeof(deckCards)) {
      deckCount = savedCount;
      storage.getBytes("cards", deckCards, sizeof(deckCards));
      for (auto &row : deckCards)
        row[21] = 0;
    }
  }
  pinMode(BTN_PIN, INPUT_PULLUP);
  randomSeed(esp_random());

  serviceOled();
  playNoteeBootAnimation();
  initNoteeBle();

  initFallbackClock();
  startNtpSync();

  currentMode = MODE_PET;
  setEmotion(EMO_HAPPY);
  pet.lastInteractionMs = millis();
  lastActivityMs = millis();
  showThought("HELLO!", 1800);
  modeToastUntil = millis() + 1500;
}

void loop() {
  serviceOled();
  receiveCards();
  updateNtpSync();
  pomo.update();
  oracle.update();
  if (currentMode != MODE_TORCH) {
    updateAutoDim();
  }

  ButtonEvent ev = pollButton();
  if (ev != BTN_NONE) {
    wakeDisplay();
  }

  if (ev == BTN_DOUBLE_CLICK) {
    currentMode = (AppMode)((currentMode + 1) % MODE_COUNT);
    modeToastUntil = millis() + 1200;
    if (currentMode == MODE_TORCH) {
      torch.applyContrast();
    } else {
      if (oledReady)
        u8g2.setContrast(255);
    }
    if (currentMode == MODE_BREATHE) {
      breathe.phaseStartMs = millis();
    }
  } else if (ev == BTN_SINGLE_CLICK) {
    if (currentMode == MODE_PET) {
      onPetInteraction();
    } else if (currentMode == MODE_GLANCE) {
      uint8_t mod = glanceCount > 0 ? glanceCount : 1;
      glanceIndex = (glanceIndex + 1) % mod;
    } else if (currentMode == MODE_DECK) {
      uint8_t mod = deckCount > 0 ? deckCount : 1;
      deckIndex = (deckIndex + 1) % mod;
    } else if (currentMode == MODE_CLOCK) {
      use24Hour = !use24Hour;
    } else if (currentMode == MODE_STOPWATCH) {
      sw.toggle();
    } else if (currentMode == MODE_POMODORO) {
      pomo.toggle();
    } else if (currentMode == MODE_BREATHE) {
      breathe.toggleActive();
    } else if (currentMode == MODE_COUNTER) {
      tally.increment();
    } else if (currentMode == MODE_ORACLE) {
      oracle.triggerRoll();
    } else if (currentMode == MODE_TORCH) {
      torch.sosMode = !torch.sosMode;
    }
  } else if (ev == BTN_LONG_PRESS) {
    if (currentMode == MODE_PET) {
      pet.autoCycle = !pet.autoCycle;
      pet.blinking = true;
      pet.blinkStart = millis();
    } else if (currentMode == MODE_GLANCE || currentMode == MODE_DECK) {
      currentMode = MODE_PET;
      modeToastUntil = millis() + 1200;
    } else if (currentMode == MODE_CLOCK) {
      if (strlen(WIFI_SSID) > 0) {
        startNtpSync();
      } else {
        flippedScreen = !flippedScreen;
        u8g2.setDisplayRotation(flippedScreen ? U8G2_R2 : U8G2_R0);
      }
    } else if (currentMode == MODE_STOPWATCH) {
      sw.reset();
    } else if (currentMode == MODE_POMODORO) {
      pomo.switchAndReset();
    } else if (currentMode == MODE_BREATHE) {
      breathe.switchPattern();
    } else if (currentMode == MODE_COUNTER) {
      tally.reset();
    } else if (currentMode == MODE_ORACLE) {
      oracle.diceMode = !oracle.diceMode;
    } else if (currentMode == MODE_TORCH) {
      torch.cycleBrightness();
    }
  }

  static unsigned long lastFrame = 0;
  unsigned long now = millis();
  if (now - lastFrame >= 30) {
    lastFrame = now;

    if (currentMode == MODE_PET) {
      updatePet();
    }

    u8g2.clearBuffer();
    u8g2.setDrawColor(1);
    if (currentMode == MODE_PET) {
      renderPet();
    } else if (currentMode == MODE_GLANCE) {
      renderGlance();
    } else if (currentMode == MODE_DECK) {
      renderDeck();
    } else if (currentMode == MODE_CLOCK) {
      renderClock();
    } else if (currentMode == MODE_STOPWATCH) {
      renderStopwatch();
    } else if (currentMode == MODE_POMODORO) {
      renderPomodoro();
    } else if (currentMode == MODE_BREATHE) {
      renderBreathe();
    } else if (currentMode == MODE_COUNTER) {
      renderCounter();
    } else if (currentMode == MODE_ORACLE) {
      renderOracle();
    } else if (currentMode == MODE_TORCH) {
      renderTorch();
    }
    renderModeToast();
    static uint8_t previous[1024];
    static bool first = true;
    const uint8_t *pixels = u8g2.getBufferPtr();
    if (first || memcmp(previous, pixels, sizeof(previous))) {
      if (!oledReady)
        return;
      if (!oledResponds()) {
        oledReady = false;
        oledRetryAt = millis() + 5000;
        first = true;
        Serial.println("OLED connection lost; retrying in 5 seconds");
        return;
      }
      u8g2.sendBuffer();
      memcpy(previous, pixels, sizeof(previous));
      first = false;
    }
  }
}
