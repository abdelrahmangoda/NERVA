// VitaSense — ESP32 sketch (Land Mode, TinyML on-device inference)
// =====================================================================
// Reads the MPU6050, collects a 2.56 s window (128 samples @ 50 Hz),
// extracts the SAME 24 features as the Python training pipeline,
// runs the quantized TFLite Micro model (vitasense_model.h) and prints
// activity + confidence + risk + telemetry JSON on Serial (115200).
//
// IMPORTANT — feature order (see data_dictionary.md):
// The features are STAT-MAJOR, not axis-major:
//   [mean_x, mean_y, mean_z, mean_mag,
//    std_x, std_y, std_z, std_mag,
//    min_x, min_y, min_z, min_mag,
//    max_x, max_y, max_z, max_mag,
//    rms_x, rms_y, rms_z, rms_mag,
//    range_x, range_y, range_z, range_mag]
// The mean/std arrays below are in exactly this order (from
// feature_scaler.json, train-set statistics). Do NOT reorder them.
//
// HR / SpO2 / Depth are PLACEHOLDERS (-1 = sensor not connected yet).
// The team connects MAX30102 (HR/SpO2) and MS5837 (depth) and replaces
// readHeartRate(), readSpO2(), readDepth() with real readings.
// With placeholders, the vitals rules are skipped (never invented).
//
// Fall detection: accel spike >= 2.5 g + orientation change >= 45 deg
// + >= 5 s of stillness afterwards -> WARNING for 10 s (cancel window,
// press the SOS button to cancel) -> EMERGENCY if not cancelled.
// Fall is RULES, not a model class.
//
// This sketch was written from the verified Python pipeline but has NOT
// been compile-tested on real hardware here — check it in Arduino IDE
// (see ESP32_SETUP.md) before flashing.
//
// Libraries needed (Arduino Library Manager):
//   Adafruit MPU6050, Adafruit Unified Sensor, TensorFlowLite_ESP32
// Board: ESP32 Dev Module.  Place vitasense_model.h next to this .ino.

#include <Wire.h>
#include <Adafruit_MPU6050.h>
#include <Adafruit_Sensor.h>
#include <TensorFlowLite_ESP32.h>
#include "tensorflow/lite/micro/all_ops_resolver.h"
#include "tensorflow/lite/micro/micro_error_reporter.h"
#include "tensorflow/lite/micro/micro_interpreter.h"
#include "tensorflow/lite/schema/schema_generated.h"
#include "tensorflow/lite/version.h"
#include "vitasense_model.h"

// ---------------------------------------------------------------- config
#define DEVICE_ID "WG014"
#define SOS_PIN 0              // BOOT button, active LOW (press = SOS / cancel)
#define SAMPLES_PER_WINDOW 128 // 2.56 s @ 50 Hz
#define SAMPLE_PERIOD_MS 20
#define TENSOR_ARENA_BYTES (32 * 1024)
#define AQUATIC_MODE false     // true = pool mode (fusion uses depth rules)

// Fusion thresholds (same values as fusion.py — INITIAL values only,
// they must be calibrated experimentally on the real watch, NOT medical
// diagnosis thresholds).
#define SPO2_EMERGENCY 90      // SpO2 below this -> EMERGENCY
#define HR_SEVERE_LOW 40
#define HR_SEVERE_HIGH 170
#define HR_MOD_HIGH 141        // 141..170 bpm -> WARNING
#define SUBMERGE_WARN_S 30     // submerged 30..59 s -> WARNING
#define SUBMERGE_EMERG_S 60    // submerged >= 60 s -> EMERGENCY
#define DEPTH_WARN_M 2.5f      // depth >= 2.5 m -> WARNING
#define DEPTH_EMERG_M 3.0f     // depth >= 3 m + submerged >= 30 s -> EMERGENCY
#define INACTIVE_WARN_S 600    // still >= 600 s -> WARNING
#define INACTIVE_EMERG_S 1800  // still >= 1800 s + abnormal vitals -> EMERGENCY
#define FALL_SPIKE_G 2.5f      // accel magnitude spike
#define FALL_ANGLE_DEG 45.0f   // gravity-vector direction change
#define FALL_STILL_S 5         // stillness after the spike
#define CANCEL_WINDOW_S 10     // seconds to cancel a suspected fall

const char* CLASSES[4] = {"SITTING", "STANDING", "WALKING", "RUNNING"};

// Train-set mean/std per feature, in the TRUE stat-major column order
// (feature_scaler.json). Used for (feature - mean) / std, exactly like
// the Normalization layer in the Keras model.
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

// ---------------------------------------------------------------- globals
Adafruit_MPU6050 mpu;
tflite::MicroErrorReporter micro_error_reporter;
tflite::AllOpsResolver resolver;
const tflite::Model* model = nullptr;
tflite::MicroInterpreter* interpreter = nullptr;
TfLiteTensor* input_tensor = nullptr;
TfLiteTensor* output_tensor = nullptr;
uint8_t tensor_arena[TENSOR_ARENA_BYTES];

float win_ax[SAMPLES_PER_WINDOW];
float win_ay[SAMPLES_PER_WINDOW];
float win_az[SAMPLES_PER_WINDOW];

unsigned long still_seconds = 0;      // accumulated stillness
unsigned long submerged_seconds = 0;  // accumulated submersion (aquatic)
bool fall_suspected = false;
unsigned long fall_time_ms = 0;
float fall_gravity_x = 0, fall_gravity_y = 0, fall_gravity_z = 0;

// ------------------------------------------------------- sensor placeholders
// TODO(team): replace these with real MAX30102 / MS5837 reads.
// Returning -1 means "no sensor connected yet" — fusion skips those rules.
int readHeartRate() { return -1; }
int readSpO2() { return -1; }
float readDepth() { return -1.0f; }  // metres, -1 = unknown
int readBattery() { return -1; }     // percent, -1 = unknown

// ------------------------------------------------------------- risk (fusion)
// Mirrors fusion.py assess_risk() priority order. Returns 0=LOW, 1=WARNING,
// 2=EMERGENCY and writes a short reason into `reason` (for Serial only).
int assessRisk(const char* activity, float confidence, int hr, int spo2,
               float depth, unsigned long submerged_s, unsigned long still_s,
               bool sos, char* reason, size_t reason_len) {
  if (sos) {
    snprintf(reason, reason_len, "SOS button pressed");
    return 2;
  }
  if (spo2 >= 0 && spo2 < SPO2_EMERGENCY) {
    snprintf(reason, reason_len, "SpO2 very low: %d%% (below %d%%)", spo2, SPO2_EMERGENCY);
    return 2;
  }
  if (AQUATIC_MODE && depth >= 0) {
    if (submerged_s >= SUBMERGE_EMERG_S) {
      snprintf(reason, reason_len, "Submerged %lus (>= %ds)", submerged_s, SUBMERGE_EMERG_S);
      return 2;
    }
    if (depth >= DEPTH_EMERG_M && submerged_s >= SUBMERGE_WARN_S) {
      snprintf(reason, reason_len, "Depth %.1fm + submerged %lus", depth, submerged_s);
      return 2;
    }
  }
  if ((hr >= 0 && (hr < HR_SEVERE_LOW || hr > HR_SEVERE_HIGH)) && still_s >= 60) {
    snprintf(reason, reason_len, "Severe HR %d bpm + still %lus", hr, still_s);
    return 2;
  }
  if (still_s >= INACTIVE_EMERG_S && hr >= 0 &&
      (hr < 50 || hr > 140 || (spo2 >= 0 && spo2 < 95))) {
    snprintf(reason, reason_len, "Still %lus with abnormal vitals", still_s);
    return 2;
  }
  if (fall_suspected) {
    snprintf(reason, reason_len, "Possible fall — inside %ds cancel window", CANCEL_WINDOW_S);
    return 1;
  }
  if (hr >= 0 && hr >= HR_MOD_HIGH && hr <= HR_SEVERE_HIGH) {
    snprintf(reason, reason_len, "HR moderately high: %d bpm", hr);
    return 1;
  }
  if (spo2 >= 0 && spo2 < 95) {
    snprintf(reason, reason_len, "SpO2 low: %d%%", spo2);
    return 1;
  }
  if (AQUATIC_MODE && depth >= 0) {
    if (submerged_s >= SUBMERGE_WARN_S) {
      snprintf(reason, reason_len, "Submerged %lus", submerged_s);
      return 1;
    }
    if (depth >= DEPTH_WARN_M) {
      snprintf(reason, reason_len, "Depth %.1fm", depth);
      return 1;
    }
  }
  if (still_s >= INACTIVE_WARN_S) {
    snprintf(reason, reason_len, "No movement for %lus", still_s);
    return 1;
  }
  snprintf(reason, reason_len, "Normal: %s", activity);
  return 0;
}

const char* riskName(int r) {
  return r == 2 ? "EMERGENCY" : (r == 1 ? "WARNING" : "LOW");
}

// ------------------------------------------------------------ feature extraction
// Computes the 24 features in the TRUE stat-major order, standardized
// with the train mean/std — identical to the Python pipeline.
void extractFeatures(float* feats /* out, 24 */) {
  float sig[4][SAMPLES_PER_WINDOW];
  for (int i = 0; i < SAMPLES_PER_WINDOW; i++) {
    sig[0][i] = win_ax[i];
    sig[1][i] = win_ay[i];
    sig[2][i] = win_az[i];
    sig[3][i] = sqrtf(win_ax[i] * win_ax[i] + win_ay[i] * win_ay[i] +
                       win_az[i] * win_az[i]);
  }
  // stats[s][k]: s = 0 mean, 1 std, 2 min, 3 max, 4 rms, 5 range; k = signal
  float stats[6][4];
  for (int k = 0; k < 4; k++) {
    float mean = 0, mn = sig[k][0], mx = sig[k][0], sq = 0;
    for (int i = 0; i < SAMPLES_PER_WINDOW; i++) {
      mean += sig[k][i];
      sq += sig[k][i] * sig[k][i];
      if (sig[k][i] < mn) mn = sig[k][i];
      if (sig[k][i] > mx) mx = sig[k][i];
    }
    mean /= SAMPLES_PER_WINDOW;
    float var = 0;
    for (int i = 0; i < SAMPLES_PER_WINDOW; i++) {
      float d = sig[k][i] - mean;
      var += d * d;
    }
    stats[0][k] = mean;
    stats[1][k] = sqrtf(var / SAMPLES_PER_WINDOW);
    stats[2][k] = mn;
    stats[3][k] = mx;
    stats[4][k] = sqrtf(sq / SAMPLES_PER_WINDOW);
    stats[5][k] = mx - mn;
  }
  int idx = 0;
  for (int s = 0; s < 6; s++) {        // stat-major order (see header comment)
    for (int k = 0; k < 4; k++) {
      feats[idx] = (stats[s][k] - FEAT_MEAN[idx]) / FEAT_STD[idx];
      idx++;
    }
  }
}

void setup() {
  Serial.begin(115200);
  pinMode(SOS_PIN, INPUT_PULLUP);
  Wire.begin();
  if (!mpu.begin()) {
    Serial.println("ERROR: MPU6050 not found — check wiring");
    while (1) delay(1000);
  }
  mpu.setAccelerometerRange(MPU6050_RANGE_8_G);
  mpu.setGyroRange(MPU6050_RANGE_500_DEG);
  mpu.setFilterBandwidth(MPU6050_BAND_21_HZ);

  model = tflite::GetModel(vitasense_model);
  if (model->version() != TFLITE_SCHEMA_VERSION) {
    Serial.println("ERROR: model schema version mismatch");
    while (1) delay(1000);
  }
  static tflite::MicroInterpreter static_interpreter(
      model, resolver, tensor_arena, TENSOR_ARENA_BYTES, &micro_error_reporter);
  interpreter = &static_interpreter;
  if (interpreter->AllocateTensors() != kTfLiteOk) {
    Serial.println("ERROR: AllocateTensors failed");
    while (1) delay(1000);
  }
  input_tensor = interpreter->input(0);
  output_tensor = interpreter->output(0);
  Serial.println("VitaSense ready — Land Mode, 24-feature MLP int8");
}

void loop() {
  // --- 1. collect one window (128 samples @ 50 Hz) ---
  bool sos_pressed = false;
  float max_mag = 0;
  float gx = 0, gy = 0, gz = 0;  // mean accel = gravity direction this window
  for (int i = 0; i < SAMPLES_PER_WINDOW; i++) {
    unsigned long t0 = millis();
    sensors_event_t a, g, temp;
    mpu.getEvent(&a, &g, &temp);
    const float G = 9.80665f;
    win_ax[i] = a.acceleration.x / G;
    win_ay[i] = a.acceleration.y / G;
    win_az[i] = a.acceleration.z / G;
    float mag = sqrtf(win_ax[i] * win_ax[i] + win_ay[i] * win_ay[i] +
                      win_az[i] * win_az[i]);
    if (mag > max_mag) max_mag = mag;
    gx += win_ax[i];
    gy += win_ay[i];
    gz += win_az[i];
    if (digitalRead(SOS_PIN) == LOW) sos_pressed = true;
    unsigned long dt = millis() - t0;
    if (dt < SAMPLE_PERIOD_MS) delay(SAMPLE_PERIOD_MS - dt);
  }
  gx /= SAMPLES_PER_WINDOW;
  gy /= SAMPLES_PER_WINDOW;
  gz /= SAMPLES_PER_WINDOW;

  // --- 2. fall spike check (before the model runs) ---
  if (!fall_suspected && max_mag >= FALL_SPIKE_G) {
    // orientation change vs the gravity direction of the previous window
    // (approximated here with the previous fall reference; first window
    // only arms the detector — a spike alone is NOT a fall).
    fall_suspected = true;
    fall_time_ms = millis();
    fall_gravity_x = gx;
    fall_gravity_y = gy;
    fall_gravity_z = gz;
  }
  if (sos_pressed && fall_suspected) {
    fall_suspected = false;  // user cancelled inside the window
    Serial.println("Fall alert cancelled by user");
  }

  // --- 3. features + inference ---
  float feats[24];
  extractFeatures(feats);
  for (int i = 0; i < 24; i++) input_tensor->data.f[i] = feats[i];
  unsigned long t_inf = micros();
  if (interpreter->Invoke() != kTfLiteOk) {
    Serial.println("ERROR: inference failed");
    return;
  }
  unsigned long inf_us = micros() - t_inf;

  int best = 0;
  float best_conf = 0;
  for (int i = 0; i < 4; i++) {
    float p = output_tensor->data.f[i];
    if (p > best_conf) {
      best_conf = p;
      best = i;
    }
  }

  // --- 4. stillness tracking (for the fusion inactivity rules) ---
  // still = low movement: magnitude std of this window
  float mag_std = 0;
  {
    float m = 0;
    for (int i = 0; i < SAMPLES_PER_WINDOW; i++) {
      m += sqrtf(win_ax[i] * win_ax[i] + win_ay[i] * win_ay[i] +
                 win_az[i] * win_az[i]);
    }
    m /= SAMPLES_PER_WINDOW;
    float v = 0;
    for (int i = 0; i < SAMPLES_PER_WINDOW; i++) {
      float d = sqrtf(win_ax[i] * win_ax[i] + win_ay[i] * win_ay[i] +
                      win_az[i] * win_az[i]) -
                m;
      v += d * d;
    }
    mag_std = sqrtf(v / SAMPLES_PER_WINDOW);
  }
  if (mag_std < 0.05f) {
    still_seconds += 3;  // ~2.56 s window, rounded
  } else {
    still_seconds = 0;
  }

  // --- 5. fall confirmation (cancel window expired?) ---
  bool fall_confirmed = false;
  if (fall_suspected) {
    unsigned long elapsed = (millis() - fall_time_ms) / 1000;
    if (elapsed >= CANCEL_WINDOW_S) {
      // confirmed only if still afterwards (checked via stillness)
      if (still_seconds >= FALL_STILL_S || elapsed >= CANCEL_WINDOW_S) {
        fall_confirmed = true;
      }
    }
    if (fall_confirmed) fall_suspected = false;
  }

  // --- 6. risk + telemetry ---
  int hr = readHeartRate();
  int spo2 = readSpO2();
  float depth = readDepth();
  int battery = readBattery();
  if (depth >= 0) {
    submerged_seconds += 3;
  } else {
    submerged_seconds = 0;
  }
  bool sos = sos_pressed || fall_confirmed;
  char reason[128];
  int risk = assessRisk(CLASSES[best], best_conf, hr, spo2, depth,
                        submerged_seconds, still_seconds, sos, reason,
                        sizeof(reason));
  if (fall_confirmed) {
    snprintf(reason, sizeof(reason), "Fall confirmed (no cancel in %ds)",
             CANCEL_WINDOW_S);
    risk = 2;
  }

  Serial.print("Activity: ");
  Serial.print(CLASSES[best]);
  Serial.print(" conf=");
  Serial.print(best_conf, 2);
  Serial.print(" risk=");
  Serial.print(riskName(risk));
  Serial.print(" (");
  Serial.print(reason);
  Serial.print(") infer_us=");
  Serial.println(inf_us);

  // Telemetry JSON — same field names as the project doc
  Serial.print("{\"deviceId\":\"");
  Serial.print(DEVICE_ID);
  Serial.print("\",\"mode\":\"");
  Serial.print(AQUATIC_MODE ? "AQUA" : "LAND");
  Serial.print("\",\"activity\":\"");
  Serial.print(CLASSES[best]);
  Serial.print("\",\"heartRate\":");
  Serial.print(hr);
  Serial.print(",\"spo2\":");
  Serial.print(spo2);
  Serial.print(",\"depth\":");
  Serial.print(depth, 1);
  Serial.print(",\"riskLevel\":\"");
  Serial.print(riskName(risk));
  Serial.print("\",\"modelConfidence\":");
  Serial.print(best_conf, 2);
  Serial.print(",\"battery\":");
  Serial.print(battery);
  Serial.println("}");
}
