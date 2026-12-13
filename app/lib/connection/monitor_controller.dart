import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../ai/inference.dart';
import '../models/ai_prediction.dart';
import '../models/telemetry.dart';
import '../storage/app_storage.dart';
import '../telemetry/esp32_source.dart';
import '../telemetry/simulation_source.dart';
import '../telemetry/telemetry_history.dart';
import '../telemetry/telemetry_source.dart';

const String kDefaultEndpoint = 'http://192.168.4.1/telemetry';
const List<int> kPollSeconds = [1, 2, 5];
const Duration _maxBackoff = Duration(seconds: 10);
const Duration _persistEvery = Duration(seconds: 30);

/// Where samples come from. Simulation is never selected automatically.
enum MonitorMode { idle, device, simulation }

enum ConnectionPhase { disconnected, connecting, connected, reconnecting }

/// Owns the device connection, automatic polling and the reading history.
class MonitorController extends ChangeNotifier {
  MonitorController({
    required AppStorage storage,
    InferenceEngine inference = const DeviceReportedInference(),
    TelemetrySource Function(Uri endpoint)? deviceSourceFactory,
    this.onSample,
    this.onSourceChanged,
  }) : _storage = storage,
       _inference = inference,
       _deviceSourceFactory = deviceSourceFactory ?? Esp32TelemetrySource.new;

  final AppStorage _storage;
  final InferenceEngine _inference;
  final TelemetrySource Function(Uri) _deviceSourceFactory;

  /// Called after every valid sample.
  final void Function(Telemetry sample, AiPrediction? prediction)? onSample;

  /// Called when the data source is replaced or stopped.
  final VoidCallback? onSourceChanged;

  final TelemetryHistory _deviceHistory = TelemetryHistory();
  final TelemetryHistory _simulationHistory = TelemetryHistory();

  TelemetrySource? _source;
  Timer? _timer;
  int _generation = 0;
  bool _busy = false;
  bool _disposed = false;
  bool _historyDirty = false;
  DateTime? _lastPersist;

  MonitorMode _mode = MonitorMode.idle;
  ConnectionPhase _phase = ConnectionPhase.disconnected;
  String _endpoint = kDefaultEndpoint;
  bool _autoConnect = false;
  Duration _pollInterval = const Duration(seconds: 1);
  Telemetry? _current;
  AiPrediction? _prediction;
  AiPrediction? _lastPrediction;
  DateTime? _lastDeviceUpdate;
  String? _error;
  int _failures = 0;
  bool _aquaticSimulation = false;

  MonitorMode get mode => _mode;
  ConnectionPhase get phase => _phase;
  String get endpoint => _endpoint;
  Duration get pollInterval => _pollInterval;
  bool get simulating => _mode == MonitorMode.simulation;
  bool get deviceSelected => _mode == MonitorMode.device;

  /// The latest valid sample, or null as soon as a read fails.
  Telemetry? get current => _current;
  bool get live => _current != null;

  AiPrediction? get prediction => _prediction;

  /// The most recent result of this session, even if no longer live.
  AiPrediction? get lastPrediction => _lastPrediction;

  DateTime? get lastDeviceUpdate => _lastDeviceUpdate;
  String? get error => _error;
  int get failures => _failures;
  bool get aquaticSimulation => _aquaticSimulation;

  TelemetryHistory get history =>
      simulating ? _simulationHistory : _deviceHistory;

  Future<void> load() async {
    final samples = await _storage.readJson(AppStorage.historyKey);
    if (samples is List) {
      _deviceHistory.addAll(
        samples.map(Telemetry.fromJson).whereType<Telemetry>(),
      );
      if (!_deviceHistory.isEmpty) {
        _lastDeviceUpdate = _deviceHistory.samples.last.timestamp;
      }
    }
    final saved = await _storage.readJson(AppStorage.connectionKey);
    if (saved is! Map) return;
    final endpoint = saved['endpoint'];
    if (endpoint is String) _endpoint = endpoint;
    final seconds = saved['pollSeconds'];
    if (seconds is int && kPollSeconds.contains(seconds)) {
      _pollInterval = Duration(seconds: seconds);
    }
    // Resume monitoring unless the user had disconnected.
    if (saved['autoConnect'] == true) connect(_endpoint);
  }

  /// Starts monitoring a device. Returns a message if [address] is not usable.
  String? connect(String address) {
    final Uri uri;
    try {
      uri = parseLocalEndpoint(address);
    } on FormatException {
      return 'Enter a private IPv4 or localhost HTTP address';
    }
    _stop();
    _simulationHistory.clear();
    // Another device's update time would be misleading.
    if (uri.toString() != _endpoint) _lastDeviceUpdate = null;
    _endpoint = uri.toString();
    _autoConnect = true;
    _mode = MonitorMode.device;
    _phase = ConnectionPhase.connecting;
    _saveConnection();
    _start(_deviceSourceFactory(uri));
    return null;
  }

  void disconnect() {
    if (_mode != MonitorMode.device) return;
    _stop();
    _autoConnect = false;
    _saveConnection();
    unawaited(flushHistory());
    notifyListeners();
  }

  /// Enabling simulation stops the device connection. Disabling it leaves the
  /// app disconnected; it never switches to a device by itself.
  void setSimulation(bool enabled) {
    if (enabled == simulating) return;
    _stop();
    _simulationHistory.clear();
    if (enabled) {
      unawaited(flushHistory());
      _mode = MonitorMode.simulation;
      _start(SimulationSource(aquatic: _aquaticSimulation));
    } else {
      notifyListeners();
    }
  }

  void setAquaticSimulation(bool aquatic) {
    if (_aquaticSimulation == aquatic) return;
    _aquaticSimulation = aquatic;
    final source = _source;
    if (source is SimulationSource) {
      source.aquatic = aquatic;
      unawaited(pollNow());
    }
    notifyListeners();
  }

  void setPollInterval(Duration interval) {
    if (_pollInterval == interval) return;
    _pollInterval = interval;
    _saveConnection();
    notifyListeners();
    unawaited(pollNow());
  }

  /// Reads immediately instead of waiting for the next scheduled poll.
  Future<void> pollNow() async {
    if (_busy || _source == null) return;
    _timer?.cancel();
    await _poll(_generation);
  }

  Future<void> flushHistory() {
    if (!_historyDirty) return Future<void>.value();
    _historyDirty = false;
    _lastPersist = DateTime.now();
    return _storage.writeJson(
      AppStorage.historyKey,
      _deviceHistory.samples.map((sample) => sample.toJson()).toList(),
    );
  }

  Future<void> clearHistory() {
    _deviceHistory.clear();
    _simulationHistory.clear();
    _historyDirty = false;
    notifyListeners();
    return _storage.remove(AppStorage.historyKey);
  }

  @override
  void dispose() {
    unawaited(flushHistory());
    _disposed = true;
    _stop();
    super.dispose();
  }

  void _start(TelemetrySource source) {
    _source = source;
    notifyListeners();
    unawaited(_poll(_generation));
  }

  void _stop() {
    _generation++;
    _timer?.cancel();
    _timer = null;
    _source?.close();
    _source = null;
    _busy = false;
    _mode = MonitorMode.idle;
    _phase = ConnectionPhase.disconnected;
    _current = null;
    _prediction = null;
    _lastPrediction = null;
    _error = null;
    _failures = 0;
    onSourceChanged?.call();
  }

  Future<void> _poll(int generation) async {
    final source = _source;
    if (source == null || generation != _generation || _busy) return;
    _busy = true;
    Telemetry? sample;
    AiPrediction? result;
    Object? failure;
    try {
      sample = await source.read();
      result = await _inference.infer(sample);
    } catch (error) {
      failure = error;
    }
    // A newer source or a disposal makes this answer irrelevant.
    if (_disposed || generation != _generation) return;
    _busy = false;

    if (failure != null || sample == null) {
      // Never keep showing old values, and never substitute simulated ones.
      _current = null;
      _prediction = null;
      _failures++;
      _error = describeError(failure);
      if (deviceSelected) _phase = ConnectionPhase.reconnecting;
    } else {
      _current = sample;
      _prediction = result;
      if (result != null) _lastPrediction = result;
      _error = null;
      _failures = 0;
      if (sample.simulated) {
        _simulationHistory.add(sample);
      } else {
        _phase = ConnectionPhase.connected;
        _lastDeviceUpdate = sample.timestamp;
        _deviceHistory.add(sample);
        _historyDirty = true;
        final last = _lastPersist;
        if (last == null || DateTime.now().difference(last) >= _persistEvery) {
          unawaited(flushHistory());
        }
      }
      onSample?.call(sample, result);
    }
    _timer?.cancel();
    _timer = Timer(_nextDelay(), () => unawaited(_poll(generation)));
    notifyListeners();
  }

  Duration _nextDelay() {
    if (_failures == 0) return _pollInterval;
    final shift = _failures > 4 ? 3 : _failures - 1;
    final delay = _pollInterval * (1 << shift);
    return delay > _maxBackoff ? _maxBackoff : delay;
  }

  void _saveConnection() {
    _storage.writeJson(AppStorage.connectionKey, {
      'endpoint': _endpoint,
      'autoConnect': _autoConnect,
      'pollSeconds': _pollInterval.inSeconds,
    });
  }

  static String describeError(Object? error) {
    if (error is TimeoutException) return 'No response from the device in time';
    if (error is FormatException) return 'Invalid telemetry: ${error.message}';
    if (error is http.ClientException) {
      return 'Could not reach the device. Check Wi-Fi and the address.';
    }
    return 'Could not read from the device';
  }
}
