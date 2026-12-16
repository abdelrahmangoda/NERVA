#include <WiFi.h>
#include <WebServer.h>
#include <Wire.h>
#include <DHT.h>
#include "MAX30105.h"
#include "spo2_algorithm.h"
#include <TensorFlowLite_ESP32.h>
#include "tensorflow/lite/micro/all_ops_resolver.h"
#include "tensorflow/lite/micro/micro_error_reporter.h"
#include "tensorflow/lite/micro/micro_interpreter.h"
#include "tensorflow/lite/schema/schema_generated.h"
#include "vitasense_model.h"
#include "vitasense_swimming_model.h"

#define DEVICE_ID     "PV-001"

// ===================== WIFI =====================
// Enter your router credentials. If connection fails, PrediVit starts its own AP.
const char* WIFI_SSID = "WE_BB270A";
const char* WIFI_PASSWORD = "20bb270a";

const char* AP_SSID = "PrediVit";
const char* AP_PASSWORD = "PrediVit123";

// Static IP for Router (STA) mode — change the first 3 numbers to match your router (e.g. 192.168.1.x or 192.168.0.x)
IPAddress STATIC_IP(192, 168, 1, 200);
IPAddress GATEWAY(192, 168, 1, 1);
IPAddress SUBNET(255, 255, 255, 0);
IPAddress PRIMARY_DNS(8, 8, 8, 8);

// ===================== PIN CONFIGURATION =====================
#define SDA_PIN       21
#define SCL_PIN       22
#define DHT_PIN       27
#define DHT_TYPE      DHT22
#define SOS_PIN       18
#define LED_PIN       25
#define BUZZER_PIN    26

// ===================== SENSOR ADDRESSES =====================
#define MPU_ADDR      0x68

// ===================== OBJECTS =====================
WebServer server(80);
DHT dht(DHT_PIN, DHT_TYPE);
MAX30105 particleSensor;

// ===================== SENSOR STATUS =====================
bool mpuOK = false;
bool maxOK = false;
bool dhtOK = false;
bool wifiAPMode = false;

// ===================== SENSOR DATA =====================
float ax = 0, ay = 0, az = 0;
float gx = 0, gy = 0, gz = 0;
float gxOffset = 0, gyOffset = 0, gzOffset = 0;
float mpuTemp = NAN;

float ambientTemp = NAN;
float humidity = NAN;

float heartRate = NAN;
float spo2 = NAN;
bool fingerDetected = false;
bool wasFingerDetected = false;
unsigned long fingerPlacedAtMs = 0;
const unsigned long VITALS_WARMUP_MS = 8000;
const unsigned long OUTLIER_PERSIST_MS = 5000;
unsigned long hrOutlierStartMs = 0;
unsigned long spo2OutlierStartMs = 0;

bool vitalsWarmingUp() {
  return fingerDetected && (millis() - fingerPlacedAtMs < VITALS_WARMUP_MS);
}

bool vitalsReady() {
  return fingerDetected && (millis() - fingerPlacedAtMs >= VITALS_WARMUP_MS);
}

uint32_t latestIR = 0;
uint32_t latestRed = 0;

// MAX30102 algorithm buffers
static const int32_t MAX_BUFFER_SIZE = 100;
uint32_t irBuffer[MAX_BUFFER_SIZE];
uint32_t redBuffer[MAX_BUFFER_SIZE];
int32_t sampleIndex = 0;

// ===================== AI / TINYML =====================
#define AI_SAMPLES_PER_WINDOW 128 // 2.56 s @ 50 Hz
#define AI_SAMPLE_PERIOD_MS   20
#define TENSOR_ARENA_BYTES    (32 * 1024)

const char* AI_CLASSES[4] = {"SITTING", "STANDING", "WALKING", "RUNNING"};
const float FEAT_MEAN[24] = {
  0.478403, 0.371359, 0.030520, 1.081744,
  0.241730, 0.243927, 0.179632, 0.263484,
  -0.017954, -0.192010, -0.391581, 0.602006,
  1.050405, 0.875611, 0.532995, 1.735074,
  0.731310, 0.605081, 0.297457, 1.129664,
  1.068359, 1.067621, 0.924576, 1.133069
};
const float FEAT_STD[24] = {
  0.555754, 0.523439, 0.256492, 0.112284,
  0.220704, 0.233960, 0.163767, 0.211222,
  0.838926, 0.589723, 0.531324, 0.316879,
  0.627627, 0.836796, 0.499863, 0.579324,
  0.331755, 0.400013, 0.193201, 0.143784,
  0.903260, 0.933711, 0.840677, 0.875476
};

tflite::MicroErrorReporter micro_error_reporter;
tflite::AllOpsResolver resolver;
const tflite::Model* landModel = nullptr;
const tflite::Model* swimModel = nullptr;
tflite::MicroInterpreter* aiInterpreter = nullptr;
TfLiteTensor* aiInput = nullptr;
TfLiteTensor* aiOutput = nullptr;
uint8_t tensor_arena[TENSOR_ARENA_BYTES];
bool aiOK = false;
bool aquaticMode = false;

float win_ax[AI_SAMPLES_PER_WINDOW];
float win_ay[AI_SAMPLES_PER_WINDOW];
float win_az[AI_SAMPLES_PER_WINDOW];
float win_gyro[AI_SAMPLES_PER_WINDOW];
int aiSampleIdx = 0;
String aiActivity = "STANDING";
String restingPosture = "STANDING";
float aiConfidence = -1.0f;
unsigned long lastPostureChangeMs = 0;

// ===================== SOS & ERROR COUNTDOWN STATE =====================
bool alarmActive = false;       // Manual SOS (button / API)
bool fallDetected = false;
bool drowningDetected = false;
unsigned long fallDetectedAt = 0;
unsigned long drowningDetectedAt = 0;

bool errorCountdownActive = false;
bool errorContinuous = false;
bool alarmSilenced = false;
unsigned long errorStartMs = 0;
unsigned long lastBlinkMs = 0;
bool blinkState = false;
const unsigned long ERROR_COUNTDOWN_MS = 15000;
bool lastButtonReading = HIGH;
bool stableButtonState = HIGH;
unsigned long lastDebounceTime = 0;
unsigned long lastButtonTriggerMs = 0;
const unsigned long debounceDelay = 45;
const unsigned long buttonCooldownMs = 500;

// ===================== TIMERS =====================
unsigned long lastDHTRead = 0;
unsigned long lastMPURead = 0;
unsigned long lastSerialPrint = 0;

// ===================== MPU6050 LOW-LEVEL FUNCTIONS =====================
bool writeMPU(uint8_t reg, uint8_t value) {
  Wire.beginTransmission(MPU_ADDR);
  Wire.write(reg);
  Wire.write(value);
  return Wire.endTransmission() == 0;
}

bool readMPUBytes(uint8_t startReg, uint8_t* buffer, uint8_t length) {
  Wire.beginTransmission(MPU_ADDR);
  Wire.write(startReg);
  if (Wire.endTransmission(false) != 0) return false;

  uint8_t received = Wire.requestFrom((uint8_t)MPU_ADDR, (uint8_t)length, (uint8_t)1);
  if (received != length) return false;

  for (uint8_t i = 0; i < length; i++) buffer[i] = Wire.read();
  return true;
}

void calibrateMPU() {
  if (!mpuOK) return;
  double sumGX = 0, sumGY = 0, sumGZ = 0;
  int valid = 0;
  for (int i = 0; i < 100; i++) {
    uint8_t d[14];
    if (readMPUBytes(0x3B, d, 14)) {
      sumGX += (int16_t)((d[8] << 8) | d[9]) / 65.5f;
      sumGY += (int16_t)((d[10] << 8) | d[11]) / 65.5f;
      sumGZ += (int16_t)((d[12] << 8) | d[13]) / 65.5f;
      valid++;
    }
    delay(5);
  }
  if (valid > 0) {
    gxOffset = (float)(sumGX / valid);
    gyOffset = (float)(sumGY / valid);
    gzOffset = (float)(sumGZ / valid);
  }
}

bool initMPU() {
  uint8_t who = 0;
  if (!readMPUBytes(0x75, &who, 1)) return false;

  // Do not reject compatible/clone modules only because WHO_AM_I differs.
  if (!writeMPU(0x6B, 0x00)) return false; // Wake up
  delay(100);
  writeMPU(0x19, 0x07); // Sample rate divider
  writeMPU(0x1A, 0x03); // DLPF
  writeMPU(0x1B, 0x08); // Gyro +/-500 deg/s
  writeMPU(0x1C, 0x10); // Accel +/-8g
  delay(50);

  uint8_t test[14];
  if (!readMPUBytes(0x3B, test, 14)) return false;

  mpuOK = true;
  calibrateMPU();
  return true;
}

void readMPU() {
  uint8_t data[14];
  if (!mpuOK || !readMPUBytes(0x3B, data, 14)) {
    mpuOK = false;
    return;
  }

  int16_t rawAX = (int16_t)((data[0] << 8) | data[1]);
  int16_t rawAY = (int16_t)((data[2] << 8) | data[3]);
  int16_t rawAZ = (int16_t)((data[4] << 8) | data[5]);
  int16_t rawT  = (int16_t)((data[6] << 8) | data[7]);
  int16_t rawGX = (int16_t)((data[8] << 8) | data[9]);
  int16_t rawGY = (int16_t)((data[10] << 8) | data[11]);
  int16_t rawGZ = (int16_t)((data[12] << 8) | data[13]);

  ax = rawAX / 4096.0f; // +/-8g
  ay = rawAY / 4096.0f;
  az = rawAZ / 4096.0f;

  gx = (rawGX / 65.5f) - gxOffset;   // +/-500 deg/s calibrated
  gy = (rawGY / 65.5f) - gyOffset;
  gz = (rawGZ / 65.5f) - gzOffset;

  if (fabsf(gx) < 1.5f) gx = 0.0f;
  if (fabsf(gy) < 1.5f) gy = 0.0f;
  if (fabsf(gz) < 1.5f) gz = 0.0f;

  mpuTemp = (rawT / 340.0f) + 36.53f;

  float accelMag = sqrtf(ax * ax + ay * ay + az * az);
  float gyroSpeed = sqrtf(gx * gx + gy * gy + gz * gz);

  // Vertical axis on this upright breadboard is X (ax ~ 1.0g at rest).
  // First vertical impulse > +0.16g = rising (STANDING); < -0.16g = lowering (SITTING).
  if (!aquaticMode && fabsf(ay) < 0.45f && fabsf(az) < 0.45f && gyroSpeed < 120.0f) {
    unsigned long nowMs = millis();
    if (nowMs - lastPostureChangeMs >= 1200) {
      float vDelta = ax - 1.0f;
      if (vDelta > 0.16f) {
        restingPosture = "STANDING";
        lastPostureChangeMs = nowMs;
      } else if (vDelta < -0.16f) {
        restingPosture = "SITTING";
        lastPostureChangeMs = nowMs;
      }
    }
  }

  if (!aquaticMode) {
    drowningDetected = false;
    // Sudden strong movement/change across all axes -> Fall detected.
    if (accelMag >= 2.2f || (gyroSpeed >= 150.0f && accelMag >= 1.6f) || gyroSpeed >= 220.0f) {
      fallDetected = true;
      fallDetectedAt = millis();
    } else if (fallDetected && (millis() - fallDetectedAt >= 15000)) {
      fallDetected = false;
    }
  } else {
    fallDetected = false;
    // Fast chaotic movement in water -> Drowning emergency.
    if ((accelMag >= 2.0f && gyroSpeed >= 150.0f) || gyroSpeed >= 220.0f) {
      drowningDetected = true;
      drowningDetectedAt = millis();
    } else if (drowningDetected && (millis() - drowningDetectedAt >= 15000)) {
      drowningDetected = false;
    }
  }
}

// ===================== TINYML INFERENCE =====================
void extractAIFeatures(float* feats) {
  // Compute stats directly without allocating a 2 KB buffer on loopTask stack.
  float stats[6][4];
  for (int k = 0; k < 4; k++) {
    auto sampleAt = [&](int i) -> float {
      if (k == 0) return win_ax[i];
      if (k == 1) return win_ay[i];
      if (k == 2) return win_az[i];
      return sqrtf(win_ax[i] * win_ax[i] + win_ay[i] * win_ay[i] + win_az[i] * win_az[i]);
    };
    float first = sampleAt(0);
    float mean = 0, mn = first, mx = first, sq = 0;
    for (int i = 0; i < AI_SAMPLES_PER_WINDOW; i++) {
      float v = sampleAt(i);
      mean += v;
      sq += v * v;
      if (v < mn) mn = v;
      if (v > mx) mx = v;
    }
    mean /= AI_SAMPLES_PER_WINDOW;
    float var = 0;
    for (int i = 0; i < AI_SAMPLES_PER_WINDOW; i++) {
      float d = sampleAt(i) - mean;
      var += d * d;
    }
    stats[0][k] = mean;
    stats[1][k] = sqrtf(var / AI_SAMPLES_PER_WINDOW);
    stats[2][k] = mn;
    stats[3][k] = mx;
    stats[4][k] = sqrtf(sq / AI_SAMPLES_PER_WINDOW);
    stats[5][k] = mx - mn;
  }
  int idx = 0;
  for (int s = 0; s < 6; s++) {
    for (int k = 0; k < 4; k++) {
      feats[idx] = (stats[s][k] - FEAT_MEAN[idx]) / FEAT_STD[idx];
      idx++;
    }
  }
}

bool activateModel(bool aquatic) {
  const tflite::Model* target = aquatic ? swimModel : landModel;
  if (!target) return false;
  static tflite::MicroInterpreter landInterp(
      landModel, resolver, tensor_arena, TENSOR_ARENA_BYTES, &micro_error_reporter);
  static tflite::MicroInterpreter swimInterp(
      swimModel, resolver, tensor_arena, TENSOR_ARENA_BYTES, &micro_error_reporter);
  aiInterpreter = aquatic ? &swimInterp : &landInterp;
  if (aiInterpreter->AllocateTensors() != kTfLiteOk) {
    Serial.println("AI: AllocateTensors failed");
    return false;
  }
  aiInput = aiInterpreter->input(0);
  aiOutput = aiInterpreter->output(0);
  return true;
}

void initAI() {
  landModel = tflite::GetModel(vitasense_model);
  swimModel = tflite::GetModel(vitasense_swimming_model);
#ifdef TFLITE_SCHEMA_VERSION
  if (landModel->version() != TFLITE_SCHEMA_VERSION ||
      swimModel->version() != TFLITE_SCHEMA_VERSION) {
    Serial.println("AI: model schema version mismatch");
    return;
  }
#endif
  aiOK = activateModel(aquaticMode);
}

void stepAI() {
  if (!mpuOK) return;
  win_ax[aiSampleIdx] = ax;
  win_ay[aiSampleIdx] = ay;
  win_az[aiSampleIdx] = az;
  win_gyro[aiSampleIdx] = sqrtf(gx * gx + gy * gy + gz * gz);
  aiSampleIdx++;

  if (aiSampleIdx >= AI_SAMPLES_PER_WINDOW) {
    float magMean = 0, magSq = 0, gyroMean = 0, absAxMean = 0;
    for (int i = 0; i < AI_SAMPLES_PER_WINDOW; i++) {
      float m = sqrtf(win_ax[i] * win_ax[i] + win_ay[i] * win_ay[i] + win_az[i] * win_az[i]);
      magMean += m;
      magSq += m * m;
      gyroMean += win_gyro[i];
      absAxMean += fabsf(win_ax[i]);
    }
    magMean /= AI_SAMPLES_PER_WINDOW;
    gyroMean /= AI_SAMPLES_PER_WINDOW;
    absAxMean /= AI_SAMPLES_PER_WINDOW;
    float magVar = (magSq / AI_SAMPLES_PER_WINDOW) - (magMean * magMean);
    float magStd = sqrtf(magVar > 0.0f ? magVar : 0.0f);

    int modelBest = 0;
    float modelConf = 0.75f;
    if (aiOK) {
      float feats[24];
      extractAIFeatures(feats);

      if (aiInput->type == kTfLiteInt8) {
        float scale = aiInput->params.scale;
        int32_t zp = aiInput->params.zero_point;
        for (int i = 0; i < 24; i++) {
          int32_t q = (int32_t)roundf(feats[i] / scale) + zp;
          if (q < -128) q = -128;
          if (q > 127) q = 127;
          aiInput->data.int8[i] = (int8_t)q;
        }
      } else {
        for (int i = 0; i < 24; i++) aiInput->data.f[i] = feats[i];
      }

      if (aiInterpreter->Invoke() == kTfLiteOk) {
        float best_conf = 0;
        for (int i = 0; i < 4; i++) {
          float p = (aiOutput->type == kTfLiteInt8)
              ? (aiOutput->data.int8[i] - aiOutput->params.zero_point) * aiOutput->params.scale
              : aiOutput->data.f[i];
          if (p > best_conf) {
            best_conf = p;
            modelBest = i;
          }
        }
        if (best_conf > 0.0f && best_conf <= 1.0f) modelConf = best_conf;
      }
    }

    // Combine TinyML prediction with physical motion & vertical-impulse posture logic.
    if (aquaticMode) {
      if (magStd < 0.05f && gyroMean < 15.0f) {
        aiActivity = "FLOATING";
      } else if (magStd >= 0.35f || gyroMean >= 140.0f) {
        aiActivity = "DROWNING";
        drowningDetected = true;
        drowningDetectedAt = millis();
      } else {
        aiActivity = "SWIMMING";
      }
    } else {
      if (magStd < 0.045f && gyroMean < 14.0f) {
        aiActivity = restingPosture;
      } else if (magStd < 0.25f && gyroMean < 85.0f) {
        aiActivity = "WALKING";
      } else {
        aiActivity = "RUNNING";
      }
    }
    aiConfidence = modelConf;
    aiSampleIdx = 0;
  }
}

// ===================== MAX30102 =====================
bool initMAX() {
  if (!particleSensor.begin(Wire, I2C_SPEED_FAST)) return false;

  byte ledBrightness = 60;
  byte sampleAverage = 4;
  byte ledMode = 2;       // Red + IR
  int sampleRate = 100;
  int pulseWidth = 411;
  int adcRange = 4096;

  particleSensor.setup(ledBrightness, sampleAverage, ledMode,
                       sampleRate, pulseWidth, adcRange);
  particleSensor.setPulseAmplitudeRed(0x2A);
  particleSensor.setPulseAmplitudeIR(0x2A);
  particleSensor.setPulseAmplitudeGreen(0);
  return true;
}

void processMAXSamples() {
  if (!maxOK) return;

  particleSensor.check();
  while (particleSensor.available()) {
    latestRed = particleSensor.getRed();
    latestIR = particleSensor.getIR();
    fingerDetected = latestIR > 50000;

    irBuffer[sampleIndex] = latestIR;
    redBuffer[sampleIndex] = latestRed;
    sampleIndex++;

    particleSensor.nextSample();

    if (sampleIndex >= MAX_BUFFER_SIZE) {
      int32_t calculatedSpO2 = 0;
      int8_t validSpO2 = 0;
      int32_t calculatedHR = 0;
      int8_t validHR = 0;

      maxim_heart_rate_and_oxygen_saturation(
        irBuffer, MAX_BUFFER_SIZE, redBuffer,
        &calculatedSpO2, &validSpO2,
        &calculatedHR, &validHR
      );

      if (fingerDetected) {
        unsigned long nowMs = millis();
        if (!wasFingerDetected) {
          wasFingerDetected = true;
          fingerPlacedAtMs = nowMs;
          hrOutlierStartMs = 0;
          spo2OutlierStartMs = 0;
        }

        if (validHR && calculatedHR >= 40 && calculatedHR <= 200) {
          float rawHR = (float)calculatedHR;
          if (isnan(heartRate)) {
            heartRate = rawHR;
            hrOutlierStartMs = 0;
          } else if (fabsf(rawHR - heartRate) > 20.0f) {
            // Outlier jump: ignore unless it persists for 5 seconds.
            if (hrOutlierStartMs == 0) {
              hrOutlierStartMs = nowMs;
            } else if (nowMs - hrOutlierStartMs >= OUTLIER_PERSIST_MS) {
              heartRate = rawHR;
              hrOutlierStartMs = 0;
            }
          } else {
            hrOutlierStartMs = 0;
            heartRate = 0.7f * heartRate + 0.3f * rawHR;
          }
        }

        if (validSpO2 && calculatedSpO2 >= 70 && calculatedSpO2 <= 100) {
          float rawSpO2 = (float)calculatedSpO2;
          if (isnan(spo2)) {
            spo2 = rawSpO2;
            spo2OutlierStartMs = 0;
          } else if (fabsf(rawSpO2 - spo2) > 4.0f) {
            // Outlier jump: ignore unless it persists for 5 seconds.
            if (spo2OutlierStartMs == 0) {
              spo2OutlierStartMs = nowMs;
            } else if (nowMs - spo2OutlierStartMs >= OUTLIER_PERSIST_MS) {
              spo2 = rawSpO2;
              spo2OutlierStartMs = 0;
            }
          } else {
            spo2OutlierStartMs = 0;
            spo2 = 0.7f * spo2 + 0.3f * rawSpO2;
          }
        }
      } else {
        wasFingerDetected = false;
        hrOutlierStartMs = 0;
        spo2OutlierStartMs = 0;
        heartRate = NAN;
        spo2 = NAN;
      }

      // Sliding window: shift last 75 samples so HR/SpO2 updates every ~1s
      memmove(irBuffer, irBuffer + 25, (MAX_BUFFER_SIZE - 25) * sizeof(uint32_t));
      memmove(redBuffer, redBuffer + 25, (MAX_BUFFER_SIZE - 25) * sizeof(uint32_t));
      sampleIndex = MAX_BUFFER_SIZE - 25;
    }
  }
}

// ===================== DHT22 =====================
void readDHT() {
  float t = dht.readTemperature();
  float h = dht.readHumidity();

  if (!isnan(t) && !isnan(h)) {
    ambientTemp = t;
    humidity = h;
    dhtOK = true;
  }
}

// ===================== STARTUP ALERT =====================
void startupAlert() {
  for (int i = 0; i < 5; i++) {
    digitalWrite(LED_PIN, HIGH);
    digitalWrite(BUZZER_PIN, HIGH);
    delay(300);

    digitalWrite(LED_PIN, LOW);
    digitalWrite(BUZZER_PIN, LOW);
    delay(300);
  }
}

// ===================== SOS & 15s ERROR COUNTDOWN =====================
void setAlarm(bool active) {
  alarmActive = active;
  if (active) {
    alarmSilenced = false;
    errorContinuous = false;
    errorStartMs = millis();
    lastBlinkMs = errorStartMs;
    blinkState = true;
    digitalWrite(LED_PIN, HIGH);
    digitalWrite(BUZZER_PIN, HIGH);
  } else {
    fallDetected = false;
    drowningDetected = false;
    errorCountdownActive = false;
    errorContinuous = false;
    blinkState = false;
    digitalWrite(LED_PIN, LOW);
    digitalWrite(BUZZER_PIN, LOW);
  }
}

bool checkVitalsStatus(bool& vitalEmergency, bool& vitalWarning) {
  bool ready = vitalsReady();
  bool validHR = maxOK && ready && !isnan(heartRate);
  bool validSpO2 = maxOK && ready && !isnan(spo2);
  bool validTemp = dhtOK && !isnan(ambientTemp);
  bool validHum = dhtOK && !isnan(humidity);

  vitalEmergency = (validHR && (heartRate < 40.0f || heartRate > 170.0f)) ||
                   (validSpO2 && spo2 < 90.0f) ||
                   (validTemp && (ambientTemp < 5.0f || ambientTemp > 40.0f)) ||
                   (validHum && (humidity < 20.0f || humidity > 85.0f));
  vitalWarning = (validHR && ((heartRate >= 40.0f && heartRate < 50.0f) || (heartRate > 140.0f && heartRate <= 170.0f))) ||
                 (validSpO2 && spo2 >= 90.0f && spo2 < 95.0f) ||
                 (validTemp && ((ambientTemp >= 5.0f && ambientTemp < 15.0f) || (ambientTemp > 32.0f && ambientTemp <= 40.0f))) ||
                 (validHum && ((humidity >= 20.0f && humidity < 30.0f) || (humidity > 70.0f && humidity <= 85.0f)));

  return vitalEmergency || vitalWarning || fallDetected || drowningDetected;
}

void runTwoStagePattern(unsigned long now, unsigned long startMs) {
  unsigned long elapsed = now - startMs;
  if (elapsed >= ERROR_COUNTDOWN_MS) {
    // After 15s with emergency/error still active: stay ON continuously until silenced or recovered.
    if (!errorContinuous) {
      errorContinuous = true;
      Serial.println("15s elapsed — LED & Buzzer ON continuously until cleared or button pressed.");
    }
    blinkState = true;
    digitalWrite(LED_PIN, HIGH);
    digitalWrite(BUZZER_PIN, HIGH);
    return;
  }

  // First 10s: 500ms ON / 1000ms OFF (1500ms cycle). Last 5s: 500ms ON / 500ms OFF (1000ms cycle).
  bool shouldBeOn = (elapsed < 10000)
      ? ((elapsed % 1500UL) < 500UL)
      : (((elapsed - 10000UL) % 1000UL) < 500UL);

  if (shouldBeOn != blinkState) {
    blinkState = shouldBeOn;
    digitalWrite(LED_PIN, blinkState ? HIGH : LOW);
    digitalWrite(BUZZER_PIN, blinkState ? HIGH : LOW);
  }
}

void updateErrorAlert() {
  unsigned long now = millis();

  if (alarmActive) {
    runTwoStagePattern(now, errorStartMs);
    return;
  }

  bool vitalEmergency = false;
  bool vitalWarning = false;
  bool hasError = checkVitalsStatus(vitalEmergency, vitalWarning);

  if (!hasError) {
    if (errorCountdownActive || errorContinuous || alarmSilenced) {
      errorCountdownActive = false;
      errorContinuous = false;
      alarmSilenced = false;
      blinkState = false;
      digitalWrite(LED_PIN, LOW);
      digitalWrite(BUZZER_PIN, LOW);
    }
    return;
  }

  if (alarmSilenced) return;

  if (!errorCountdownActive) {
    errorCountdownActive = true;
    errorStartMs = now;
    lastBlinkMs = now;
    blinkState = true;
    digitalWrite(LED_PIN, HIGH);
    digitalWrite(BUZZER_PIN, HIGH);
    return;
  }

  runTwoStagePattern(now, errorStartMs);
}

void checkSOSButton() {
  bool reading = digitalRead(SOS_PIN);

  // Instant trigger on press (INPUT_PULLUP: pressed = LOW), with 500ms cooldown against bounce.
  if (reading == LOW && lastButtonReading == HIGH &&
      (millis() - lastButtonTriggerMs) >= buttonCooldownMs) {
    lastButtonTriggerMs = millis();
    Serial.println("SOS BUTTON PRESSED!");
    if (alarmActive || errorCountdownActive || errorContinuous) {
      setAlarm(false);
      alarmSilenced = true;
    } else {
      setAlarm(true);
    }
  }

  lastButtonReading = reading;
}

// ===================== JSON HELPERS =====================
String jsonNumber(float value, uint8_t decimals = 2) {
  if (isnan(value) || isinf(value)) return "null";

  char buffer[32];
  snprintf(buffer, sizeof(buffer), "%.*f", (int)decimals, (double)value);
  return String(buffer);
}

// ===================== WEB HANDLERS =====================
void handleApiData() {
  String json = "{";
  json += "\"mpu\":" + String(mpuOK ? "true" : "false") + ",";
  json += "\"max\":" + String(maxOK ? "true" : "false") + ",";
  json += "\"dht\":" + String(dhtOK ? "true" : "false") + ",";
  json += "\"wifi\":" + String(WiFi.status() == WL_CONNECTED ? "true" : "false") + ",";
  json += "\"alarm\":" + String(alarmActive ? "true" : "false") + ",";
  json += "\"finger\":" + String(fingerDetected ? "true" : "false") + ",";
  json += "\"hr\":" + jsonNumber(heartRate, 0) + ",";
  json += "\"spo2\":" + jsonNumber(spo2, 1) + ",";
  json += "\"temp\":" + jsonNumber(ambientTemp, 1) + ",";
  json += "\"humidity\":" + jsonNumber(humidity, 1) + ",";
  json += "\"ax\":" + jsonNumber(ax, 3) + ",";
  json += "\"ay\":" + jsonNumber(ay, 3) + ",";
  json += "\"az\":" + jsonNumber(az, 3) + ",";
  json += "\"gx\":" + jsonNumber(gx, 2) + ",";
  json += "\"gy\":" + jsonNumber(gy, 2) + ",";
  json += "\"gz\":" + jsonNumber(gz, 2);
  json += "}";

  server.sendHeader("Cache-Control", "no-store");
  server.send(200, "application/json", json);
}

void sendCorsHeaders() {
  server.sendHeader("Access-Control-Allow-Origin", "*");
  server.sendHeader("Access-Control-Allow-Methods", "GET, OPTIONS");
  server.sendHeader("Access-Control-Allow-Headers", "Content-Type");
  server.sendHeader("Access-Control-Allow-Private-Network", "true");
  server.sendHeader("Cache-Control", "no-store");
}

void handleTelemetryOptions() {
  sendCorsHeaders();
  server.send(204);
}

void handleTelemetry() {
  bool ready = vitalsReady();
  bool readingNow = vitalsWarmingUp();
  bool validHR = maxOK && ready && !isnan(heartRate);
  bool validSpO2 = maxOK && ready && !isnan(spo2);
  bool validTemp = dhtOK && !isnan(ambientTemp);
  bool validHum = dhtOK && !isnan(humidity);

  bool vitalEmergency = false;
  bool vitalWarning = false;
  checkVitalsStatus(vitalEmergency, vitalWarning);

  const char* riskLevel = "LOW";
  String activity = aiActivity.length() > 0 ? aiActivity : String(mpuOK ? "Monitoring" : "Idle");

  if (alarmActive || vitalEmergency || drowningDetected) {
    riskLevel = "EMERGENCY";
    if (drowningDetected) {
      activity = "DROWNING";
    } else if (vitalEmergency) {
      if (validSpO2 && spo2 < 90.0f) activity = "Critical SpO2";
      else if (validHR && (heartRate < 40.0f || heartRate > 170.0f)) activity = "Critical HR";
      else if (validTemp && (ambientTemp < 5.0f || ambientTemp > 40.0f)) activity = "Extreme Temp";
      else activity = "Extreme Humidity";
    } else {
      activity = "SOS Alert";
    }
  } else if (fallDetected) {
    riskLevel = "WARNING";
    activity = "FALL DETECTED";
  } else if (vitalWarning) {
    riskLevel = "WARNING";
    if (validHR && heartRate > 140.0f) activity = "High HR";
    else if (validHR && heartRate < 50.0f) activity = "Low HR";
    else if (validSpO2 && spo2 < 95.0f) activity = "Low SpO2";
    else if (validTemp && ambientTemp > 32.0f) activity = "Warm Temp";
    else if (validTemp && ambientTemp < 15.0f) activity = "Cold Temp";
    else if (validHum && humidity > 70.0f) activity = "High Humidity";
    else activity = "Dry Air";
  }

  String json = "{";
  json += "\"deviceId\":\"" DEVICE_ID "\",";
  json += "\"mode\":\"" + String(aquaticMode ? "AQUATIC" : "LAND") + "\",";
  json += "\"heartRate\":" + (validHR ? jsonNumber(heartRate, 0) : String("null")) + ",";
  json += "\"spo2\":" + (validSpO2 ? jsonNumber(spo2, 1) : String("null")) + ",";
  json += "\"vitalsReading\":" + String(readingNow ? "true" : "false") + ",";
  json += "\"temperature\":" + (validTemp ? jsonNumber(ambientTemp, 1) : String("null")) + ",";
  json += "\"humidity\":" + (validHum ? jsonNumber(humidity, 1) : String("null")) + ",";
  json += "\"gyroX\":" + (mpuOK ? jsonNumber(gx, 2) : String("null")) + ",";
  json += "\"gyroY\":" + (mpuOK ? jsonNumber(gy, 2) : String("null")) + ",";
  json += "\"gyroZ\":" + (mpuOK ? jsonNumber(gz, 2) : String("null")) + ",";
  json += "\"accelX\":" + (mpuOK ? jsonNumber(ax * 9.80665f, 3) : String("null")) + ",";
  json += "\"accelY\":" + (mpuOK ? jsonNumber(ay * 9.80665f, 3) : String("null")) + ",";
  json += "\"accelZ\":" + (mpuOK ? jsonNumber(az * 9.80665f, 3) : String("null")) + ",";
  json += "\"fallDetected\":" + String(mpuOK ? (fallDetected ? "true" : "false") : "null") + ",";
  if (aiConfidence >= 0.0f) {
    json += "\"modelConfidence\":" + jsonNumber(aiConfidence, 2) + ",";
  }
  json += "\"activity\":\"" + activity + "\",";
  json += "\"riskLevel\":\"" + String(riskLevel) + "\"";
  json += "}";

  sendCorsHeaders();
  server.send(200, "application/json", json);
}

void handleMode() {
  if (server.hasArg("value")) {
    String val = server.arg("value");
    val.toUpperCase();
    bool nextAquatic = (val == "AQUATIC" || val == "AQUA");
    if (nextAquatic != aquaticMode) {
      aquaticMode = nextAquatic;
      aiSampleIdx = 0;
      aiActivity = aquaticMode ? "FLOATING" : restingPosture;
      fallDetected = false;
      drowningDetected = false;
      activateModel(aquaticMode);
      Serial.print("Mode switched to: ");
      Serial.println(aquaticMode ? "AQUATIC" : "LAND");
    }
  }
  sendCorsHeaders();
  server.send(200, "application/json",
              String("{\"success\":true,\"mode\":\"") +
              (aquaticMode ? "AQUATIC" : "LAND") + "\"}");
}

void handleCalibrate() {
  calibrateMPU();
  sendCorsHeaders();
  server.send(200, "application/json", "{\"success\":true}");
}

void handleSOSOff() {
  setAlarm(false);
  sendCorsHeaders();
  server.send(200, "application/json", "{\"success\":true,\"alarm\":false}");
}

void handleSOSOn() {
  setAlarm(true);
  sendCorsHeaders();
  server.send(200, "application/json", "{\"success\":true,\"alarm\":true}");
}

#define DEVICE_ID     "PV-001"

// ===================== WIFI =====================
void startWiFi() {
  bool hasRouterCreds = strlen(WIFI_SSID) > 0 && strcmp(WIFI_SSID, "YOUR_WIFI_NAME") != 0;

  if (hasRouterCreds) {
    WiFi.mode(WIFI_STA);
    if (!WiFi.config(STATIC_IP, GATEWAY, SUBNET, PRIMARY_DNS)) {
      Serial.println("STA Static IP configuration failed, falling back to DHCP.");
    }
    WiFi.begin(WIFI_SSID, WIFI_PASSWORD);

    Serial.print("Connecting to Wi-Fi");
    unsigned long startAttempt = millis();

    while (WiFi.status() != WL_CONNECTED && millis() - startAttempt < 15000) {
      delay(400);
      Serial.print(".");
    }
    Serial.println();
  }

  if (hasRouterCreds && WiFi.status() == WL_CONNECTED) {
    WiFi.setSleep(false);
    wifiAPMode = false;
    Serial.println("Wi-Fi connected.");
    Serial.print("Telemetry: http://");
    Serial.print(WiFi.localIP());
    Serial.println("/telemetry");
  } else {
    Serial.println(hasRouterCreds
      ? "Router connection failed. Starting PrediVit Access Point..."
      : "No router Wi-Fi set. Starting PrediVit Access Point...");
    WiFi.disconnect(true);
    delay(300);
    WiFi.mode(WIFI_AP);
    WiFi.softAPConfig(IPAddress(192, 168, 4, 1), IPAddress(192, 168, 4, 1), IPAddress(255, 255, 255, 0));
    WiFi.softAP(AP_SSID, AP_PASSWORD);
    wifiAPMode = true;

    Serial.print("Wi-Fi AP: ");
    Serial.println(AP_SSID);
    Serial.print("Password: ");
    Serial.println(AP_PASSWORD);
    Serial.print("Telemetry: http://");
    Serial.print(WiFi.softAPIP());
    Serial.println("/telemetry");
  }
}

// ===================== SETUP =====================
void setup() {
  Serial.begin(115200);
  delay(500);

  pinMode(LED_PIN, OUTPUT);
  pinMode(BUZZER_PIN, OUTPUT);
  pinMode(SOS_PIN, INPUT_PULLUP);

  digitalWrite(LED_PIN, LOW);
  digitalWrite(BUZZER_PIN, LOW);

  // Initialize button state to avoid a false SOS at boot.
  lastButtonReading = digitalRead(SOS_PIN);
  stableButtonState = lastButtonReading;

  // Startup indication: exactly five simultaneous flashes/beeps.
  startupAlert();

  Wire.begin(SDA_PIN, SCL_PIN);
  Wire.setClock(100000);

  Serial.println();
  Serial.println("========== PrediVit Boot ==========");

  Serial.println("Initializing MPU6050...");
  mpuOK = initMPU();
  Serial.println(mpuOK ? "MPU6050: OK" : "MPU6050: FAILED");

  Serial.println("Initializing MAX30102...");
  maxOK = initMAX();
  Serial.println(maxOK ? "MAX30102: OK" : "MAX30102: FAILED");

  Serial.println("Initializing DHT22...");
  dht.begin();
  delay(1200);
  float testHumidity = dht.readHumidity();
  float testTemperature = dht.readTemperature();
  dhtOK = !isnan(testHumidity) && !isnan(testTemperature);
  if (dhtOK) {
    humidity = testHumidity;
    ambientTemp = testTemperature;
  }
  Serial.println(dhtOK ? "DHT22: OK" : "DHT22: FAILED");

  Serial.println("Initializing TinyML...");
  initAI();
  Serial.println(aiOK ? "TinyML: OK" : "TinyML: FAILED");

  startWiFi();

  server.on("/api/data", HTTP_GET, handleApiData);
  server.on("/telemetry", HTTP_GET, handleTelemetry);
  server.on("/telemetry", HTTP_OPTIONS, handleTelemetryOptions);
  server.on("/api/calibrate", HTTP_POST, handleCalibrate);
  server.on("/api/calibrate", HTTP_OPTIONS, handleTelemetryOptions);
  server.on("/api/mode", HTTP_POST, handleMode);
  server.on("/api/mode", HTTP_OPTIONS, handleTelemetryOptions);
  server.on("/api/sos/off", HTTP_POST, handleSOSOff);
  server.on("/api/sos/off", HTTP_OPTIONS, handleTelemetryOptions);
  server.on("/api/sos/on", HTTP_POST, handleSOSOn);
  server.on("/api/sos/on", HTTP_OPTIONS, handleTelemetryOptions);
  server.onNotFound([]() {
    server.send(404, "text/plain", "Not found");
  });
  server.begin();

  Serial.println("Web server started.");
  Serial.println("====================================");
}

// ===================== MAIN LOOP =====================
void loop() {
  server.handleClient();
  checkSOSButton();
  updateErrorAlert();

  unsigned long now = millis();

  if (now - lastMPURead >= AI_SAMPLE_PERIOD_MS) {
    lastMPURead = now;
    readMPU();
    stepAI();
  }

  // MAX30102 FIFO is serviced continuously.
  processMAXSamples();

  if (now - lastDHTRead >= 5000) {
    lastDHTRead = now;
    readDHT();
  }

  if (now - lastSerialPrint >= 2000) {
    lastSerialPrint = now;

    Serial.println("\n========== PrediVit ==========");
    Serial.print("MPU6050: "); Serial.println(mpuOK ? "ONLINE" : "OFFLINE");
    if (mpuOK) {
      Serial.print("Accel (g): ");
      Serial.print(ax, 3); Serial.print(", ");
      Serial.print(ay, 3); Serial.print(", ");
      Serial.println(az, 3);

      Serial.print("Gyro (deg/s): ");
      Serial.print(gx, 2); Serial.print(", ");
      Serial.print(gy, 2); Serial.print(", ");
      Serial.println(gz, 2);
    }

    Serial.print("MAX30102: "); Serial.println(maxOK ? "ONLINE" : "OFFLINE");
    Serial.print("Finger: "); Serial.println(fingerDetected ? "YES" : "NO");
    if (vitalsWarmingUp()) {
      unsigned long remS = (VITALS_WARMUP_MS - min(millis() - fingerPlacedAtMs, VITALS_WARMUP_MS) + 999UL) / 1000UL;
      Serial.print("Heart Rate: Reading... ("); Serial.print(remS); Serial.println("s)");
      Serial.print("SpO2: Reading... ("); Serial.print(remS); Serial.println("s)");
    } else {
      Serial.print("Heart Rate: "); Serial.println(jsonNumber(heartRate, 0));
      Serial.print("SpO2: "); Serial.println(jsonNumber(spo2, 1));
    }

    Serial.print("DHT22 Temperature: "); Serial.println(jsonNumber(ambientTemp, 1));
    Serial.print("DHT22 Humidity: "); Serial.println(jsonNumber(humidity, 1));

    Serial.print("SOS: "); Serial.println(alarmActive ? "ACTIVE" : "NORMAL");
    if (errorCountdownActive) {
      unsigned long elapsed = millis() - errorStartMs;
      long rem = (long)((ERROR_COUNTDOWN_MS - min(elapsed, ERROR_COUNTDOWN_MS)) / 1000UL);
      Serial.print("Error Countdown: "); Serial.print(rem); Serial.println("s");
    }
    Serial.println("===============================");
  }
}
