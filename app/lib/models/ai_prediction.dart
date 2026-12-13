import 'telemetry.dart';

/// Output of a prediction provider. Every field except the timestamp is
/// optional so that nothing has to be invented when a model is silent.
class AiPrediction {
  const AiPrediction({
    required this.timestamp,
    required this.simulated,
    this.activity,
    this.risk = RiskLevel.unknown,
    this.confidence,
  });

  final DateTime timestamp;
  final bool simulated;
  final String? activity;
  final RiskLevel risk;

  /// 0 to 1, only when the model actually provides it.
  final double? confidence;

  /// True only when the reported activity explicitly names a fall. A false
  /// value does NOT mean "no fall": the contract has no fall-status field.
  bool get reportsFall => activity?.toLowerCase().contains('fall') ?? false;
}
