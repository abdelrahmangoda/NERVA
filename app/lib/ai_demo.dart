// Demo-only data and replaceable inference interface. No medical thresholds or
// actual model are implemented here. A real ESP32 adapter can replace these.
enum DemoScenario { normal, fall, aquaticDistress }

class MotionSample {
  const MotionSample({required this.gx, required this.gy, required this.gz,
    required this.ax, required this.ay, required this.az});
  final double gx, gy, gz; // degrees/second
  final double ax, ay, az; // meters/second squared
}

class AiInput {
  const AiInput({required this.motion, required this.heartRate,
    required this.spo2, required this.depth, required this.submersion,
    required this.aquatic});
  final MotionSample motion;
  final int heartRate, spo2, submersion;
  final double depth;
  final bool aquatic;
}

class AiPrediction {
  const AiPrediction(this.activity, this.risk, this.note);
  final String activity, risk, note;
}

abstract class InferenceEngine {
  Future<AiPrediction> predict(AiInput input);
}

// Intentionally scripted, not a trained model. The scripted scenario determines
// the outcome. In production an adapter should read validated edge predictions.
class DemoInferenceEngine implements InferenceEngine {
  const DemoInferenceEngine(this.scenario);
  final DemoScenario scenario;
  @override
  Future<AiPrediction> predict(AiInput input) async {
    switch (scenario) {
      case DemoScenario.normal:
        return AiPrediction(input.aquatic ? 'Swimming' : 'Walking', 'LOW',
          'Scripted normal activity sample.');
      case DemoScenario.fall:
        return const AiPrediction('Potential fall', 'WARNING',
          'Scripted sudden movement and orientation change.');
      case DemoScenario.aquaticDistress:
        return const AiPrediction('Aquatic distress risk', 'EMERGENCY',
          'Scripted aquatic safety event. Not a drowning diagnosis.');
    }
  }
}

AiInput demoInput(DemoScenario scenario, bool aquatic) {
  switch (scenario) {
    case DemoScenario.fall:
      return const AiInput(motion: MotionSample(gx: 145.0, gy: -82.0, gz: 61.0,
        ax: 12.5, ay: -3.2, az: 6.1), heartRate: 78, spo2: 98,
        depth: 0, submersion: 0, aquatic: false);
    case DemoScenario.aquaticDistress:
      return const AiInput(motion: MotionSample(gx: 68.0, gy: -54.0, gz: 93.0,
        ax: 4.5, ay: -2.4, az: 8.2), heartRate: 145, spo2: 91,
        depth: 1.8, submersion: 52, aquatic: true);
    case DemoScenario.normal:
      return AiInput(motion: aquatic
        ? const MotionSample(gx: 28.4, gy: -16.2, gz: 12.8, ax: 2.1, ay: -1.4, az: 9.3)
        : const MotionSample(gx: 1.2, gy: -0.8, gz: 2.4, ax: 0.3, ay: -0.2, az: 9.8),
        heartRate: aquatic ? 118 : 78, spo2: aquatic ? 96 : 98,
        depth: aquatic ? 1.4 : 0, submersion: aquatic ? 18 : 0, aquatic: aquatic);
  }
}


// The UI receives one coherent sample and its prediction from a source.
// A future authenticated Firestore / ESP32 adapter can implement this contract.
class MonitorFrame {
  const MonitorFrame(this.input, this.prediction, this.timestamp, {
    this.battery = 82, this.available = const {'heartRate', 'spo2', 'gyro', 'depth', 'submersion', 'mode'},
  });
  final int? battery;
  final Set<String> available;
  bool has(String field) => available.contains(field);
  final AiInput input;
  final AiPrediction prediction;
  final DateTime timestamp;
}

abstract class MonitoringSource {
  Future<MonitorFrame> read({required bool aquatic, required int tick});
}

class DemoMonitoringSource implements MonitoringSource {
  const DemoMonitoringSource();
  @override
  Future<MonitorFrame> read({required bool aquatic, required int tick}) async {
    // A scripted 30-second cycle: 20 seconds normal, 5 seconds of
    // a simulated risk event, then 5 seconds of normal activity.
    // Not a real safety algorithm, medical threshold or trained model.
    final phase = tick % 6;
    final scenario = phase == 4
        ? (aquatic ? DemoScenario.aquaticDistress : DemoScenario.fall)
        : DemoScenario.normal;
    final base = demoInput(scenario, aquatic);
    final delta = ((tick % 5) - 2) * 0.2;
    final m = base.motion;
    final sample = AiInput(
      motion: MotionSample(gx: m.gx + delta, gy: m.gy - delta,
        gz: m.gz + delta * 2, ax: m.ax + delta, ay: m.ay - delta,
        az: m.az + delta * 0.5),
      heartRate: base.heartRate + (tick % 5) - 2,
      spo2: base.spo2 - (tick % 2),
      depth: base.depth, submersion: aquatic && scenario == DemoScenario.normal
        ? 5 * (phase + 1) : base.submersion,
      aquatic: aquatic,
    );
    final prediction = await DemoInferenceEngine(scenario).predict(sample);
    return MonitorFrame(sample, prediction, DateTime.now());
  }
}
