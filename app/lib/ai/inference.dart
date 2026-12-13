import '../models/ai_prediction.dart';
import '../models/telemetry.dart';

/// Runs automatically on every sample. A TinyML, on-phone or cloud model can
/// replace [DeviceReportedInference] without touching the UI.
abstract class InferenceEngine {
  /// Returns null when no model produced anything for this sample.
  Future<AiPrediction?> infer(Telemetry sample);
}

/// No model runs in the app: it passes on what the source reported.
class DeviceReportedInference implements InferenceEngine {
  const DeviceReportedInference();

  @override
  Future<AiPrediction?> infer(Telemetry sample) async {
    if (sample.activity == null && sample.risk == RiskLevel.unknown) {
      return null;
    }
    return AiPrediction(
      timestamp: sample.timestamp,
      simulated: sample.simulated,
      activity: sample.activity,
      risk: sample.risk,
      confidence: sample.modelConfidence,
    );
  }
}
