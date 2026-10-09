
#include <Arduino.h>
#include <Wire.h>
#include <Adafruit_MPU6050.h>
#include <Adafruit_Sensor.h>

// ===== VitaSense Pin Configuration =====
const int HR_PIN = 34;
const int SPO2_PIN = 35;
const int SOS_BUTTON = 18;
const int LED_PIN = 25;
const int BUZZER_PIN = 26;

const int SDA_PIN = 21;
const int SCL_PIN = 22;

// ===== Timing =====
const unsigned long TELEMETRY_INTERVAL = 1000;
const unsigned long RISK_CONFIRM_TIME = 3000;
const unsigned long SOS_COUNTDOWN = 10000;
const unsigned long DEBOUNCE_MS = 40;

// ===== MPU6050 =====
Adafruit_MPU6050 mpu;
bool mpuAvailable = false;

// ===== State =====
unsigned long lastTelemetry = 0;
unsigned long riskStartedAt = 0;
unsigned long countdownStartedAt = 0;
unsigned long lastButtonChange = 0;

bool countdownActive = false;
bool emergencyActive = false;
bool riskEpisodeTriggered = false;

bool lastButtonReading = HIGH;
bool stableButtonState = HIGH;

int heartRate = 0;
int spo2 = 0;

float ax = 0, ay = 0, az = 0;
float gx = 0, gy = 0, gz = 0;

// ===== Emergency Functions =====
void startCountdown(const char* reason) {
  if (countdownActive || emergencyActive) return;

  countdownActive = true;
  countdownStartedAt = millis();

  Serial.printf(
    "{\"event\":\"countdown_started\","
    "\"reason\":\"%s\",\"seconds\":10}\n",
    reason
  );
}

void cancelCountdown() {
  countdownActive = false;
  digitalWrite(LED_PIN, LOW);
  noTone(BUZZER_PIN);

  Serial.println("{\"event\":\"countdown_cancelled\"}");
}

void triggerEmergency(const char* reason) {
  countdownActive = false;
  emergencyActive = true;

  digitalWrite(LED_PIN, HIGH);
  tone(BUZZER_PIN, 2000);

  Serial.printf(
    "{\"event\":\"emergency\","
    "\"reason\":\"%s\"}\n",
    reason
  );
}

// ===== Button Handling =====
void handleButton() {
  bool reading = digitalRead(SOS_BUTTON);

  if (reading != lastButtonReading) {
    lastButtonChange = millis();
    lastButtonReading = reading;
  }

  if (millis() - lastButtonChange < DEBOUNCE_MS) {
    return;
  }

  if (reading != stableButtonState) {
    stableButtonState = reading;

    if (stableButtonState == LOW) {
      if (countdownActive) {
        cancelCountdown();
      } else if (emergencyActive) {
        emergencyActive = false;
        digitalWrite(LED_PIN, LOW);
        noTone(BUZZER_PIN);

        Serial.println(
          "{\"event\":\"emergency_reset\"}"
        );
      } else {
        startCountdown("manual_sos");
      }
    }
  }
}

// ===== Virtual HR and SpO2 =====
void readVirtualSensors() {
  int hrRaw = analogRead(HR_PIN);
  int spo2Raw = analogRead(SPO2_PIN);

  // Simulated values only.
  heartRate = map(hrRaw, 0, 4095, 40, 180);
  spo2 = map(spo2Raw, 0, 4095, 80, 100);
}

// ===== MPU6050 =====
void readMotionSensor() {
  if (!mpuAvailable) return;

  sensors_event_t accel, gyro, temp;
  mpu.getEvent(&accel, &gyro, &temp);

  ax = accel.acceleration.x;
  ay = accel.acceleration.y;
  az = accel.acceleration.z;

  gx = gyro.gyro.x;
  gy = gyro.gyro.y;
  gz = gyro.gyro.z;
}

// ===== Basic Risk Rules =====
bool isRiskyReading() {
  return heartRate > 120 ||
         heartRate < 50 ||
         spo2 < 92;
}

void handleRiskDetection() {
  unsigned long now = millis();

  if (!isRiskyReading()) {
    riskStartedAt = 0;
    riskEpisodeTriggered = false;
    return;
  }

  if (riskStartedAt == 0) {
    riskStartedAt = now;
  }

  if (!riskEpisodeTriggered &&
      now - riskStartedAt >= RISK_CONFIRM_TIME) {
    riskEpisodeTriggered = true;
    startCountdown("abnormal_reading");
  }
}

// ===== Countdown =====
void handleCountdown() {
  if (!countdownActive) return;

  unsigned long elapsed = millis() - countdownStartedAt;

  digitalWrite(LED_PIN, (elapsed / 250) % 2);

  if ((elapsed % 1000) < 100) {
    tone(BUZZER_PIN, 1500);
  } else {
    noTone(BUZZER_PIN);
  }

  if (elapsed >= SOS_COUNTDOWN) {
    triggerEmergency("countdown_expired");
  }
}

// ===== JSON Telemetry =====
void publishTelemetry() {
  unsigned long now = millis();

  if (now - lastTelemetry < TELEMETRY_INTERVAL) {
    return;
  }

  lastTelemetry = now;

  Serial.printf(
    "{\"type\":\"telemetry\","
    "\"hr\":%d,"
    "\"spo2\":%d,"
    "\"ax\":%.2f,\"ay\":%.2f,\"az\":%.2f,"
    "\"gx\":%.2f,\"gy\":%.2f,\"gz\":%.2f,"
    "\"mpu_ok\":%s,"
    "\"risk\":%s,"
    "\"countdown\":%s,"
    "\"emergency\":%s}\n",
    heartRate, spo2,
    ax, ay, az,
    gx, gy, gz,
    mpuAvailable ? "true" : "false",
    isRiskyReading() ? "true" : "false",
    countdownActive ? "true" : "false",
    emergencyActive ? "true" : "false"
  );
}

// ===== Setup =====
void setup() {
  Serial.begin(115200);

  pinMode(SOS_BUTTON, INPUT_PULLUP);
  pinMode(LED_PIN, OUTPUT);
  pinMode(BUZZER_PIN, OUTPUT);

  analogReadResolution(12);

  digitalWrite(LED_PIN, LOW);
  noTone(BUZZER_PIN);

  Wire.begin(SDA_PIN, SCL_PIN);

  mpuAvailable = mpu.begin();

  if (mpuAvailable) {
    mpu.setAccelerometerRange(MPU6050_RANGE_8_G);
    mpu.setGyroRange(MPU6050_RANGE_500_DEG);
    mpu.setFilterBandwidth(MPU6050_BAND_21_HZ);

    Serial.println("{\"event\":\"mpu6050_ready\"}");
  } else {
    Serial.println("{\"event\":\"mpu6050_not_found\"}");
  }

  Serial.println("{\"event\":\"vitasense_started\"}");
}

// ===== Main Loop =====
void loop() {
  handleButton();

  readVirtualSensors();
  readMotionSensor();

  handleRiskDetection();
  handleCountdown();

  publishTelemetry();
}