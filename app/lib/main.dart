import 'dart:async';
import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/material.dart';
// Firebase setup is intentionally deferred for this offline demo.
import 'ai_demo.dart';
import 'esp32_source.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Do not initialize the web-only Firebase configuration on Android.
  // A platform-specific configuration can be connected at integration time.
  final store = DemoStore();
  final initial = await store.load();
  runApp(VitaSense(store: store, initial: initial));
}

// Day: cool aqua, white, teal, violet and warm yellow.
// Night: black, charcoal, lavender, soft yellow and cyan.
// Device-local demo persistence only; never use for real medical records.
class DemoStore {
  final prefs = SharedPreferencesAsync();
  Future<void> _queue = Future<void>.value();
  Future<Map<String, dynamic>> load() async {
    final result = <String, dynamic>{};
    for (final key in ['appearance', 'notifications', 'events']) {
      try {
        final raw = await prefs.getString('vitasense.demo.$key');
        if (raw != null) result[key] = jsonDecode(raw);
      } catch (e) { debugPrint('Demo storage read failed: $e'); }
    }
    return result;
  }
  void save(String key, Object value) {
    final snapshot = jsonEncode(value);
    _queue = _queue.then((_) async {
      try { await prefs.setString('vitasense.demo.$key', snapshot); }
      catch (e) { debugPrint('Demo storage write failed: $e'); }
    });
  }
}

class VitaSense extends StatefulWidget {
  const VitaSense({super.key, required this.store, required this.initial});
  final DemoStore store;
  final Map<String, dynamic> initial;
  @override
  State<VitaSense> createState() => _VitaSenseState();
}

class _VitaSenseState extends State<VitaSense> {
  late bool night;
  @override
  void initState() {
    super.initState();
    night = widget.initial['appearance'] is bool ? widget.initial['appearance'] as bool : true;
  }

  ThemeData makeTheme(bool dark) {
    final background = Color(dark ? 0xFF080809 : 0xFFE0F4F5);
    final surface = Color(dark ? 0xFF181819 : 0xFFFFFFFF);
    final primary = Color(dark ? 0xFFD0B4FF : 0xFF007F91);
    final scheme = ColorScheme.fromSeed(
      seedColor: primary,
      brightness: dark ? Brightness.dark : Brightness.light,
    ).copyWith(
      primary: primary,
      onPrimary: Color(dark ? 0xFF221535 : 0xFFFFFFFF),
      surface: surface,
      onSurface: Color(dark ? 0xFFF7F5FA : 0xFF173842),
      onSurfaceVariant: Color(dark ? 0xFFB9B6C0 : 0xFF49646B),
      outline: Color(dark ? 0xFF77737D : 0xFF829EA5),
      outlineVariant: Color(dark ? 0xFF303033 : 0xFFC8E6E8),
      secondary: Color(dark ? 0xFFFFE18C : 0xFF6C56B1),
      secondaryContainer: Color(dark ? 0xFF382D49 : 0xFFBCEEF0),
      onSecondaryContainer: Color(dark ? 0xFFF1E8FF : 0xFF004C58),
      error: Color(dark ? 0xFFFF818B : 0xFFBD263D),
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
      appBarTheme: AppBarTheme(backgroundColor: background, foregroundColor: scheme.onSurface, elevation: 0, scrolledUnderElevation: 0),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        indicatorColor: scheme.secondaryContainer,
        elevation: 0,
      ),
      dividerColor: scheme.outlineVariant,
    );
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'VitaSense',
    debugShowCheckedModeBanner: false,
    theme: makeTheme(false),
    darkTheme: makeTheme(true),
    themeMode: night ? ThemeMode.dark : ThemeMode.light,
    home: Home(night: night, store: widget.store, initial: widget.initial,
      onThemeChanged: (value) {
        setState(() => night = value);
        widget.store.save('appearance', value);
      }),
  );
}

class Home extends StatefulWidget {
  const Home({super.key, required this.night, required this.onThemeChanged,
    required this.store, required this.initial});
  final DemoStore store;
  final Map<String, dynamic> initial;
  final bool night;
  final ValueChanged<bool> onThemeChanged;
  @override
  State<Home> createState() => _HomeState();
}

class DemoAlert {
  DemoAlert({required this.title, required this.risk, required this.time,
    required this.mode, required this.details, this.manual = false, this.liveTest = false});
  final String title, risk, mode, details;
  final DateTime time;
  final bool manual, liveTest;
  bool reviewed = false;
  String response = 'New';
  Map<String, dynamic> toJson() => {'title': title, 'risk': risk, 'time': time.toIso8601String(),
    'mode': mode, 'details': details, 'manual': manual, 'reviewed': reviewed, 'response': response};
  factory DemoAlert.fromJson(Map<String, dynamic> json) {
    final event = DemoAlert(title: json['title'] as String, risk: json['risk'] as String,
      time: DateTime.parse(json['time'] as String), mode: json['mode'] as String,
      details: json['details'] as String, manual: json['manual'] == true);
    event.reviewed = json['reviewed'] == true;
    final response = json['response'];
    if (response is String && ['New', 'Acknowledged', 'Resolved'].contains(response)) event.response = response;
    return event;
  }
}

class _HomeState extends State<Home> {
  ColorScheme get colors => Theme.of(context).colorScheme;
  Color get mint => Color(widget.night ? 0xFF91E7B5 : 0xFF087A63);
  Color get aqua => Color(widget.night ? 0xFF81DFF4 : 0xFF007E94);
  Color get purple => Color(widget.night ? 0xFFD0B4FF : 0xFF7251B5);
  Color get yellow => Color(widget.night ? 0xFFFFE18C : 0xFF926100);
  Color get danger => colors.error;
  Color get alertRed => Color(widget.night ? 0xFFFF4D5A : 0xFFD90429);
  Color get muted => colors.onSurfaceVariant;
  Color get panel => colors.surface;
  int tab = 0;
  bool aquatic = false;
  bool emergency = false;
  bool inferenceRunning = false;
  int generation = 0;
  int tick = 0;
  Timer? monitorTimer;
  MonitoringSource monitoringSource = const DemoMonitoringSource();
  bool get liveTest => monitoringSource is Esp32MonitoringSource;
  String endpoint = 'http://192.168.4.1/telemetry';
  bool get connected => liveTest && frame != null && monitoringError == null;
  String get sourceLabel => liveTest ? 'ESP32 test' : 'Demo';
  String get connectionLabel => !liveTest ? 'Demo mode • no device connected' : connected ? 'Receiving ESP32 test data' : monitoringError ?? 'Connecting…';
  bool hasField(String name) => frame?.has(name) ?? false;
  String valueOf(String name, String value) => hasField(name) ? value : '—';
  bool get displayAquatic => liveTest ? (frame?.input.aquatic ?? false) : aquatic;
  MonitorFrame? frame;
  final List<MonitorFrame> healthSamples = [];
  String? monitoringError;
  AiPrediction? get prediction => frame?.prediction;
  AiInput get sample => frame?.input ?? demoInput(DemoScenario.normal, aquatic);
  final List<DemoAlert> alerts = [];
  DemoAlert? selectedAlert;
  String notificationChannel = 'Telegram';
  bool demoNotifications = true;
  String historyRisk = 'All';
  String historyResponse = 'All';
  void saveEvents() => widget.store.save('events', alerts.where((e) => !e.liveTest).map((e) => e.toJson()).toList());
  void saveNotifications() => widget.store.save('notifications', {
    'channel': notificationChannel, 'enabled': demoNotifications,
  });
  String dateLabel(DateTime time) => '${time.day.toString().padLeft(2, '0')}/${time.month.toString().padLeft(2, '0')}/${time.year}';
  void advanceResponse(DemoAlert event) {
    setState(() {
      event.reviewed = true;
      event.response = event.response == 'New' ? 'Acknowledged' : 'Resolved';
    });
    saveEvents();
  }
  final TextEditingController contactController = TextEditingController();
  DemoAlert? get pendingAlert {
    for (final level in ['EMERGENCY', 'WARNING']) {
      for (final alert in alerts) {
        if (alert.liveTest == liveTest && !alert.reviewed && alert.risk == level) return alert;
      }
    }
    return null;
  }

  void recordAlert(DemoAlert alert) {
    alerts.insert(0, alert);
    final sameSource = alerts.where((e) => e.liveTest == alert.liveTest).toList();
    if (sameSource.length > 100) {
      final removed = sameSource.last;
      alerts.remove(removed);
      if (identical(selectedAlert, removed)) selectedAlert = null;
    }
    if (!alert.liveTest) saveEvents();
  }

  void reviewAlert(DemoAlert alert, {bool fromHistory = false}) {
    setState(() {
      alert.reviewed = true;
      selectedAlert = alert;
      tab = fromHistory || alert.manual ? 3 : 2;
    });
    saveEvents();
  }

  @override
  void initState() {
    super.initState();
    final saved = widget.initial['events'];
    if (saved is List) {
      for (final item in saved.take(100)) {
        try { alerts.add(DemoAlert.fromJson(Map<String, dynamic>.from(item as Map))); }
        catch (_) { /* Skip malformed demo records. */ }
      }
    }
    final notification = widget.initial['notifications'];
    if (notification is Map) {
      final channel = notification['channel'];
      if (channel == 'Telegram' || channel == 'WhatsApp') notificationChannel = channel as String;
      if (notification['enabled'] is bool) demoNotifications = notification['enabled'] as bool;
    }
    unawaited(refreshMonitoring());
    monitorTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!inferenceRunning) unawaited(refreshMonitoring());
    });
  }

  @override
  void dispose() {
    monitorTimer?.cancel();
    contactController.dispose();
    final source = monitoringSource;
    if (source is Esp32MonitoringSource) source.close();
    generation++;
    super.dispose();
  }

  void setAquatic(bool value) {
    if (liveTest || aquatic == value) return;
    setState(() {
      aquatic = value;
      generation++;
      tick = 0;
      frame = null;
      monitoringError = null;
      inferenceRunning = false;
    });
    unawaited(refreshMonitoring());
  }

  Future<void> refreshMonitoring() async {
    if (inferenceRunning) return;
    final request = ++generation;
    final source = monitoringSource;
    inferenceRunning = true;
    try {
      final next = await source.read(aquatic: aquatic, tick: tick++);
      if (!mounted || request != generation) return;
      final previous = prediction?.risk;
      setState(() {
        frame = next;
        healthSamples.add(next);
        if (healthSamples.length > 60) healthSamples.removeAt(0);
        monitoringError = null;
        inferenceRunning = false;
        if (['WARNING', 'EMERGENCY'].contains(next.prediction.risk) && next.prediction.risk != previous) {
          recordAlert(DemoAlert(title: next.prediction.activity,
            risk: next.prediction.risk, time: next.timestamp,
            mode: next.input.aquatic ? 'Aquatic' : 'Land', liveTest: liveTest,
            details: '${next.prediction.note} HR: ${next.has('heartRate') ? next.input.heartRate : '—'} BPM • SpO₂: ${next.has('spo2') ? next.input.spo2 : '—'}% • Depth: ${next.has('depth') ? next.input.depth.toStringAsFixed(1) : '—'} m • Submersion: ${next.has('submersion') ? next.input.submersion : '—'} s.'));
        }
      });
    } catch (error) {
      if (!mounted || request != generation) return;
      setState(() {
        frame = null;
        monitoringError = liveTest ? 'No valid ESP32 data • retrying' : 'Monitoring unavailable — waiting for next update';
        debugPrint('Monitoring failed: $error');
        inferenceRunning = false;
      });
    }
  }

  String clockLabel(DateTime time) => '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}:${time.second.toString().padLeft(2, '0')}';
  Color riskColor(String risk) => risk == 'EMERGENCY' ? danger : risk == 'WARNING' ? yellow : risk == 'LOW' ? mint : muted;
  String activityLabel() => switch (prediction?.activity) {
    'Potential fall' => 'Fall',
    'Aquatic distress risk' => 'Distress',
    'Swimming' => 'Swim',
    'Walking' => 'Walk',
    null => '—',
    'Unknown' => '—',
    _ => prediction!.activity,
  };

  void alert(String type) {
    setState(() {
      emergency = true;
      recordAlert(DemoAlert(title: type, risk: 'EMERGENCY', time: DateTime.now(),
        mode: displayAquatic ? 'Aquatic' : 'Land', details: 'Manual SOS demonstration. No remote notification sent.', manual: true, liveTest: liveTest));
    });
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Demo alert recorded locally. No remote message sent.')));
  }

  Future<void> sos() async {
    final accepted = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
      title: const Text('Trigger demo SOS?'),
      content: const Text('This prototype records a simulated event only. No emergency service or contact will be notified.'),
      actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Trigger SOS'))],
    ));
    if (!mounted) return;
    if (accepted == true) alert('Manual SOS');
  }

  Widget card(Widget child) => Material(
    color: panel,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(20),
      side: BorderSide(color: colors.outlineVariant),
    ),
    clipBehavior: Clip.antiAlias,
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: child,
    ),
  );

  Widget metric(String label, String value, String unit, IconData icon, Color color) => card(Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [Icon(icon, color: color), const SizedBox(height: 12), Text(label, style: TextStyle(color: muted)), const SizedBox(height: 5), Text(value, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 30, fontWeight: FontWeight.w700, color: color)), Text(unit, style: TextStyle(color: muted))],
  ));

  Widget gyroMetric() {
    if (!hasField('gyro')) {
      return metric('Gyroscope', '—', '°/s', Icons.rotate_right, purple);
    }
    final m = sample.motion;
    final peak = [m.gx.abs(), m.gy.abs(), m.gz.abs()].reduce((a, b) => a > b ? a : b);
    final axis = peak == m.gx.abs() ? 'X' : peak == m.gy.abs() ? 'Y' : 'Z';
    return card(Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.rotate_right, color: purple),
        const SizedBox(height: 12),
        Text('Gyroscope', style: TextStyle(color: muted)),
        const SizedBox(height: 5),
        Text(peak.toStringAsFixed(0), style: TextStyle(fontSize: 30, fontWeight: FontWeight.w700, color: purple)),
        Text('Peak °/s', style: TextStyle(color: muted)),
        const SizedBox(height: 12),
        Text('Axis $axis • X ${m.gx.toStringAsFixed(0)} • Y ${m.gy.toStringAsFixed(0)} • Z ${m.gz.toStringAsFixed(0)}',
            maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: muted, fontSize: 12)),
      ],
    ));
  }

  Widget metrics(List<Widget> items) => LayoutBuilder(builder: (context, constraints) {
    final columns = constraints.maxWidth >= 850 ? (items.length == 5 ? 5 : 4) : constraints.maxWidth >= 680 ? 3 : constraints.maxWidth >= 300 ? 2 : 1;
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: items
          .map((item) => SizedBox(
                width: (constraints.maxWidth - (columns - 1) * 12) / columns,
                child: item,
              ))
          .toList(),
    );
  });

  Widget status() {
    final risk = emergency ? 'EMERGENCY' : prediction?.risk ?? 'UNKNOWN';
    final label = risk == 'LOW' ? 'LOW RISK' : risk == 'UNKNOWN' ? (connected ? 'AI STATUS UNKNOWN' : 'AWAITING DATA') : risk;
    final detail = emergency ? 'Manual SOS simulation active' : risk == 'UNKNOWN' ? (monitoringError ?? (connected ? 'Telemetry received • AI prediction unavailable' : 'Waiting for first sample')) : risk == 'LOW' ? 'Normal monitoring • $sourceLabel' : 'Safety event reported • $sourceLabel';
    final color = riskColor(risk);
    return card(Row(children: [
      Icon(risk == 'LOW' ? Icons.verified_user_outlined : risk == 'UNKNOWN' ? Icons.info_outline : Icons.warning_amber_rounded, color: color, size: 36),
      const SizedBox(width: 14),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(label, style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 20)), Text(detail, style: TextStyle(color: muted))])),
      if (emergency) TextButton(onPressed: () => setState(() => emergency = false), child: const Text('Reset SOS')),
    ]));
  }

  Widget heading(String title, String subtitle) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold)), const SizedBox(height: 4), Text(subtitle, style: TextStyle(color: muted)), const SizedBox(height: 20)]);

  void switchSource(MonitoringSource source) {
    final old = monitoringSource;
    setState(() {
      generation++;
      inferenceRunning = false;
      monitoringSource = source;
      frame = null;
      monitoringError = null;
      healthSamples.clear();
      selectedAlert = null;
      emergency = false;
      tick = 0;
      // Do not retain previous hardware test records across sessions.
      alerts.removeWhere((e) => e.liveTest);
    });
    if (old is Esp32MonitoringSource) old.close();
    unawaited(refreshMonitoring());
  }

  Future<void> connectDevice() async {
    String entered = endpoint;
    String? validation;
    final url = await showDialog<Uri>(context: context, builder: (ctx) => StatefulBuilder(
      builder: (ctx, update) => AlertDialog(
        title: const Text('Connect ESP32'),
        content: SizedBox(width: 420, child: SingleChildScrollView(child: Column(
          mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Connect your phone or PC to the same Wi-Fi as the ESP32. Enter its telemetry endpoint.'),
            const SizedBox(height: 12),
            TextFormField(initialValue: entered, keyboardType: TextInputType.url,
              onChanged: (v) { entered = v; if (validation != null) update(() => validation = null); },
              decoration: InputDecoration(labelText: 'Telemetry URL', hintText: 'http://192.168.4.1/telemetry', errorText: validation)),
            const SizedBox(height: 12),
            const Text('Local prototype test only. Use a trusted network and synthetic test data. HTTP is not encrypted.'),
          ],
        ))),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () {
            try { Navigator.pop(ctx, parseLocalEndpoint(entered)); }
            catch (_) { update(() => validation = 'Enter a private IPv4 or localhost HTTP URL'); }
          }, child: const Text('Connect'))],
      ),
    ));
    if (!mounted || url == null) return;
    endpoint = url.toString();
    switchSource(Esp32MonitoringSource(url));
  }

  Widget connectionCard() => card(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    Row(children: [Icon(liveTest ? Icons.wifi : Icons.sensors, color: connected ? mint : aqua), const SizedBox(width: 12),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Device connection', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
        Text(connectionLabel, style: TextStyle(color: connected ? mint : muted)),
        if (liveTest) Text(endpoint, style: TextStyle(color: muted, fontSize: 12)),
      ]))]),
    const SizedBox(height: 12),
    FilledButton.tonalIcon(onPressed: liveTest ? () => switchSource(const DemoMonitoringSource()) : connectDevice,
      icon: Icon(liveTest ? Icons.link_off : Icons.link), label: Text(liveTest ? 'Disconnect • return to Demo' : 'Connect Device')),
    if (liveTest && !connected) TextButton(onPressed: connectDevice, child: const Text('Change address / retry')),
  ]));

  Widget dashboard() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    heading('Your health', 'Overview • $sourceLabel'), connectionCard(), const SizedBox(height: 12), status(), const SizedBox(height: 16),
    metrics([
      metric('Heart rate', valueOf('heartRate', sample.heartRate.toString()), 'BPM', Icons.favorite_border, purple),
      metric('Blood oxygen', valueOf('spo2', sample.spo2.toString()), 'SpO₂ %', Icons.air, aqua),
      metric('Activity', activityLabel(), sourceLabel, Icons.directions_walk, mint),
      gyroMetric(),
      metric('Battery', frame?.battery?.toString() ?? '—', '%', Icons.battery_charging_full, yellow),
    ]), const SizedBox(height: 16),
    card(SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Aquatic mode'), subtitle: Text(liveTest ? 'Mode from device (read only; off while awaiting data)' : aquatic ? 'Swimming monitoring enabled (demo)' : 'Land monitoring enabled (demo)'), value: displayAquatic, onChanged: liveTest ? null : setAquatic)),
    const SizedBox(height: 16),
    FilledButton.icon(onPressed: sos, icon: const Icon(Icons.sos), label: const Text('Emergency SOS — demo'), style: FilledButton.styleFrom(backgroundColor: alertRed, foregroundColor: Colors.white, minimumSize: const Size(0, 54), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)))),
  ]);

  Widget aquaticPage() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    heading('Aquatic safety', 'Depth and submersion monitoring'),
    card(SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Aquatic mode'), subtitle: liveTest ? const Text('Mode from device (read only; off while awaiting data)') : null, value: displayAquatic, onChanged: liveTest ? null : setAquatic)),
    const SizedBox(height: 16), status(), const SizedBox(height: 16),
    metrics([
      metric('Depth', displayAquatic ? valueOf('depth', sample.depth.toStringAsFixed(1)) : '—', 'meters', Icons.water, aqua),
      metric('Submersion', displayAquatic ? valueOf('submersion', sample.submersion.toString()) : '—', 'seconds', Icons.timer_outlined, yellow),
      metric('Pool zone', !liveTest && aquatic ? 'B2' : '—', liveTest ? 'Not supplied' : 'Demo location', Icons.location_on_outlined, purple),
      metric('Activity', liveTest && !hasField('mode') ? '—' : displayAquatic ? activityLabel() : 'Land', sourceLabel, Icons.pool, mint),
    ]), const SizedBox(height: 16),
    Text('$sourceLabel monitoring runs automatically. Not a drowning detector.', style: TextStyle(color: muted)),
  ]);

  Widget aiPage() {
    final result = prediction;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      heading('AI monitoring', 'Automatic predictions • Edge AI • Sensor fusion'),
      if (selectedAlert != null && !selectedAlert!.manual) ...[
        alertDetails(selectedAlert!), const SizedBox(height: 12),
      ],
      card(Row(children: [Icon(Icons.info_outline, color: aqua), const SizedBox(width: 12), Expanded(child: Text(liveTest ? 'Prototype ESP32 telemetry. AI results must come from firmware; no trained model runs in the app. No alerts are sent remotely.' : 'Simulation only. No trained model or physical sensor is connected. No alerts are sent remotely.', style: TextStyle(color: muted)))])),
      const SizedBox(height: 12),
      card(Row(children: [Icon(Icons.psychology_outlined, color: purple), const SizedBox(width: 12), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('AI engine', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        Text(monitoringError ?? (result == null ? 'Waiting for $sourceLabel data' : liveTest && result.risk == 'UNKNOWN' ? 'Telemetry active • AI pending' : 'Active ($sourceLabel) • Automatic'), style: TextStyle(color: result == null ? muted : mint)),
      ])), Icon(Icons.autorenew, color: result == null ? muted : mint)])),
      const SizedBox(height: 12),
      card(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('AI monitoring', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 6), Text('Automatic updates every 5 seconds while the app is running.', style: TextStyle(color: muted)),
        const SizedBox(height: 12),
        if (result == null) Text('Awaiting prediction', style: TextStyle(color: muted))
        else ...[Text('${sourceLabel.toUpperCase()} RESULT • ${result.risk}', style: TextStyle(color: riskColor(result.risk), fontWeight: FontWeight.bold)),
          const SizedBox(height: 5), Text(result.activity, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
          Text(result.note, style: TextStyle(color: muted))],
        const SizedBox(height: 12), const Divider(),
        Text('Last update: ${frame == null ? '—' : clockLabel(frame!.timestamp)}', style: TextStyle(color: muted)),
        const SizedBox(height: 8), Text('Model confidence: unavailable • TinyML not verified', style: TextStyle(color: muted)),
      ])),
      const SizedBox(height: 12),
      card(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('Detection modules', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        for (final module in [
          ('Activity recognition', result?.activity ?? 'Awaiting sample', Icons.directions_walk),
          ('Fall detection', result == null || result.risk == 'UNKNOWN' ? 'Awaiting prediction' : result.activity == 'Potential fall' ? 'Possible fall • $sourceLabel' : 'No fall reported in sample', Icons.warning_amber_rounded),
          ('Aquatic safety', !displayAquatic ? 'Standby • Land mode' : result == null || result.risk == 'UNKNOWN' ? 'Awaiting prediction' : result.activity == 'Aquatic distress risk' ? 'Risk reported • $sourceLabel' : 'Monitoring • $sourceLabel', Icons.pool),
          ('Sensor fusion', liveTest ? 'Firmware output • Validation pending' : 'Scripted demo • Real model pending', Icons.device_hub),
        ]) ListTile(contentPadding: EdgeInsets.zero, leading: Icon(module.$3, color: purple),
          title: Text(module.$1), subtitle: Text(module.$2)),
      ])),
      const SizedBox(height: 12),
      card(ListTile(contentPadding: EdgeInsets.zero, leading: Icon(Icons.memory, color: mint), title: const Text('Edge AI integration'),
        subtitle: Text(liveTest ? connectionLabel : 'ESP32 / TinyML: not connected. Future predictions and motion streams will be supplied by the wearable.'))),
    ]);
  }

  Widget alertDetails(DemoAlert event) => card(Column(
    crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [Icon(Icons.warning_amber_rounded, color: riskColor(event.risk)), const SizedBox(width: 8),
        Expanded(child: Text('${event.risk} • ${event.title}', style: TextStyle(color: riskColor(event.risk), fontWeight: FontWeight.bold))),
        IconButton(tooltip: 'Close event details', onPressed: () => setState(() => selectedAlert = null), icon: const Icon(Icons.close))]),
      Text('${dateLabel(event.time)} • ${clockLabel(event.time)} • ${event.mode} • ${event.liveTest ? 'ESP32 test' : 'Demo'} event', style: TextStyle(color: muted)),
      const SizedBox(height: 8), Text(event.details),
      const SizedBox(height: 8), Text('Recorded event; current readings may have changed.', style: TextStyle(color: muted)),
      const Divider(),
      Text('Response: ${event.response}', style: TextStyle(fontWeight: FontWeight.w600, color: event.response == 'Resolved' ? mint : muted)),
      if (event.response != 'Resolved') Align(alignment: Alignment.centerRight, child: FilledButton.tonal(
        onPressed: () => advanceResponse(event), child: Text(event.response == 'New' ? 'Acknowledge' : 'Mark resolved'))),
    ],
  ));

  Widget notificationBanner(DemoAlert event) {
    final color = riskColor(event.risk);
    return Material(
      color: Color.alphaBlend(color.withValues(alpha: 0.12), panel),
      child: Padding(padding: const EdgeInsets.fromLTRB(16, 8, 8, 8), child: Row(children: [
        Icon(Icons.notifications_active_outlined, color: color), const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text('${event.risk} • ${event.title}', style: TextStyle(color: color, fontWeight: FontWeight.bold)),
          Text('Unreviewed ${event.liveTest ? 'ESP32 test' : 'demo'} event • ${dateLabel(event.time)} ${clockLabel(event.time)}', style: TextStyle(color: muted)),
        ])),
        TextButton(onPressed: () => reviewAlert(event), child: const Text('View')),
        IconButton(tooltip: 'Dismiss notification (keeps history)', onPressed: () { setState(() => event.reviewed = true); saveEvents(); }, icon: const Icon(Icons.close, size: 20)),
      ])),
    );
  }

  Future<void> clearDemoHistory() async {
    final confirmed = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
      title: const Text('Clear current history?'),
      content: const Text('This removes events for the current data source. Monitoring will continue.'),
      actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Clear history'))],
    ));
    if (!mounted || confirmed != true) return;
    setState(() { alerts.removeWhere((e) => e.liveTest == liveTest); selectedAlert = null; });
    saveEvents();
  }

  Widget history() {
    final sourceEvents = alerts.where((e) => e.liveTest == liveTest).toList();
    final filtered = sourceEvents.where((e) =>
      (historyRisk == 'All' || (historyRisk == 'SOS' ? e.manual : e.risk == historyRisk)) &&
      (historyResponse == 'All' || (historyResponse == 'Open' ? e.response != 'Resolved' : e.response == historyResponse))).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      heading('Event history', liveTest ? 'ESP32 test events • Session only' : 'Demo records • Stored locally • Latest 100 events'),
      card(ListTile(contentPadding: EdgeInsets.zero, leading: Icon(Icons.show_chart, color: aqua), title: const Text('Health trends'), subtitle: Text('Session charts • $sourceLabel readings'), trailing: const Icon(Icons.chevron_right), onTap: openHealthTrends)), const SizedBox(height: 12),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final pair in [('Total', sourceEvents.length, purple), ('Warnings', sourceEvents.where((e) => e.risk == 'WARNING').length, yellow),
          ('Emergencies', sourceEvents.where((e) => e.risk == 'EMERGENCY').length, danger), ('Open', sourceEvents.where((e) => e.response != 'Resolved').length, aqua)])
          Chip(label: Text('${pair.$1}  ${pair.$2}', style: TextStyle(color: pair.$3, fontWeight: FontWeight.w600))),
      ]),
      const SizedBox(height: 14),
      card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Event type', style: TextStyle(fontWeight: FontWeight.w600)),
        Wrap(spacing: 6, children: [for (final entry in [('All', 'All'), ('WARNING', 'Warnings'), ('EMERGENCY', 'Emergencies'), ('SOS', 'Manual SOS')])
          ChoiceChip(label: Text(entry.$2), selected: historyRisk == entry.$1, onSelected: (_) => setState(() => historyRisk = entry.$1))]),
        const SizedBox(height: 8),
        const Text('Response', style: TextStyle(fontWeight: FontWeight.w600)),
        Wrap(spacing: 6, children: [for (final value in ['All', 'Open', 'Acknowledged', 'Resolved'])
          ChoiceChip(label: Text(value), selected: historyResponse == value, onSelected: (_) => setState(() => historyResponse = value))]),
      ])),
      const SizedBox(height: 14),
      if (selectedAlert != null) ...[alertDetails(selectedAlert!), const SizedBox(height: 12)],
      if (filtered.isEmpty) card(const Text('No events match these filters.')),
      for (final event in filtered) Padding(padding: const EdgeInsets.only(bottom: 10), child: card(ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(event.manual ? Icons.sos : Icons.warning_amber_rounded, color: riskColor(event.risk)),
        title: Text(event.title), subtitle: Text('${event.risk} • ${event.mode} • ${dateLabel(event.time)} ${clockLabel(event.time)}\n${event.response} • ${event.reviewed ? 'Reviewed' : 'Unreviewed'}'),
        isThreeLine: true, trailing: const Icon(Icons.chevron_right), onTap: () => reviewAlert(event, fromHistory: true)))),
      const SizedBox(height: 8),
      Text('Prototype history is not a medical record. Device test events are not persisted.', style: TextStyle(color: muted)),
      if (sourceEvents.isNotEmpty) Align(alignment: Alignment.centerRight, child: TextButton.icon(
        onPressed: clearDemoHistory, icon: const Icon(Icons.delete_outline), label: const Text('Clear current history'))),
    ]);
  }

  void openPreview(String title, Widget Function(BuildContext, StateSetter) content) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (context) => Scaffold(
      appBar: AppBar(title: Text(title)),
      body: StatefulBuilder(builder: (context, localSetState) => SafeArea(child: Center(child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760), child: SingleChildScrollView(
          padding: const EdgeInsets.all(18), child: content(context, localSetState)))))),
    )));
  }

  String messagePreview(DemoAlert? event) {
    final recipient = contactController.text.trim().isEmpty ? 'Demo recipient' : contactController.text.trim();
    final when = event == null ? 'Example event' : '${dateLabel(event.time)} ${clockLabel(event.time)}';
    return 'DEMO SAFETY ALERT\nTo: $recipient\nDevice: VS-001\nEvent: ${event?.title ?? 'Potential fall (example)'}\nRisk: ${event?.risk ?? 'WARNING'}\nMode: ${event?.mode ?? 'Land'}\n$when\nPlease review the event.\nSimulation only — not delivered.';
  }

  void openNotifications() {
    final demoEvents = alerts.where((e) => !e.liveTest).toList();
    final latest = demoEvents.isEmpty ? null : demoEvents.first;
    openPreview('Emergency notifications', (context, update) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      heading('Notification setup', 'Local preview only • No messages are sent'),
      card(SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Enable demo message preview'),
        value: demoNotifications, onChanged: (value) { setState(() => demoNotifications = value); saveNotifications(); update(() {}); })),
      const SizedBox(height: 12),
      card(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('Preferred channel', style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        DropdownButton<String>(isExpanded: true, value: notificationChannel,
          items: const [DropdownMenuItem(value: 'Telegram', child: Text('Telegram')), DropdownMenuItem(value: 'WhatsApp', child: Text('WhatsApp'))],
          onChanged: (value) { if (value == null) return; setState(() => notificationChannel = value); saveNotifications(); update(() {}); }),
        const SizedBox(height: 8), TextField(controller: contactController, onChanged: (_) => update(() {}), decoration: const InputDecoration(labelText: 'Demo recipient label', hintText: 'e.g. Pool lifeguard')),
        const SizedBox(height: 8), Text('No real contact information or bot credentials needed. Channel preference is saved locally; recipient label is session-only.', style: TextStyle(color: muted)),
      ])),
      const SizedBox(height: 12),
      if (demoNotifications) card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('$notificationChannel • Message preview', style: TextStyle(color: aqua, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8), Text(latest == null ? 'Example message' : 'Latest event at opening', style: TextStyle(color: muted)),
        const SizedBox(height: 8), SelectableText(messagePreview(latest)),
        const SizedBox(height: 8), OutlinedButton.icon(onPressed: () async {
          try {
            await Clipboard.setData(ClipboardData(text: messagePreview(latest)));
            if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Demo message copied — not sent.')));
          } catch (_) {
            if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not copy; select the preview text instead.')));
          }
        }, icon: const Icon(Icons.copy), label: const Text('Copy demo message')),
        const SizedBox(height: 8), Text('API integration pending • No messages are sent.', style: TextStyle(color: muted)),
      ])),
    ],
  ));
  }

  void openLifeguard() {
    // Snapshot at opening; no real role, location or live remote monitoring.
    final snapshot = alerts.where((e) => e.liveTest == liveTest).toList();
    final currentRisk = prediction?.risk ?? 'UNKNOWN';
    final mode = displayAquatic ? 'Aquatic' : 'Land';
    openPreview('Lifeguard preview', (context, update) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      heading('Pool safety', '$sourceLabel snapshot • not an authenticated lifeguard account'),
      card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('VitaSense VS-001', style: TextStyle(fontWeight: FontWeight.bold)),
        Text('$mode • ${mode == 'Aquatic' ? liveTest ? 'Zone not supplied' : 'Pool zone B2 (demo)' : 'Not in pool'}'),
        Text('Risk: $currentRisk', style: TextStyle(color: riskColor(currentRisk))),
      ])), const SizedBox(height: 12),
      const Text('Emergency queue', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)), const SizedBox(height: 8),
      if (snapshot.isEmpty) card(const Text('No recorded events for this source.')),
      for (final event in snapshot) Padding(padding: const EdgeInsets.only(bottom: 10), child: card(Column(
        crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('${event.risk} • ${event.title}', style: TextStyle(color: riskColor(event.risk), fontWeight: FontWeight.bold)),
          Text('${clockLabel(event.time)} • ${event.mode} • ${event.response}'),
          if (event.response != 'Resolved') Align(alignment: Alignment.centerRight, child: TextButton(
            onPressed: () { advanceResponse(event); update(() {}); },
            child: Text(event.response == 'New' ? 'Acknowledge' : 'Resolve'))),
        ],
      ))),
      Text('Reopen this preview for the latest snapshot. Actions are local demonstrations only.', style: TextStyle(color: muted)),
    ]));
  }

  void openAdmin() => openPreview('Admin preview', (context, update) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    heading('System overview', 'Demo inventory • no admin permissions or backend changes'),
    for (final item in [
      ('Users', 'Demo user • authentication pending'), ('Devices', connected ? 'VS-001 • receiving test data' : 'VS-001 • not connected'),
      ('Lifeguards', 'Role access pending'), ('Pools & zones', 'Demo pool • B2'),
      ('Gateways', 'Underwater gateway • not connected'), ('Emergency events', 'Local prototype history only'),
    ]) Padding(padding: const EdgeInsets.only(bottom: 10), child: card(ListTile(contentPadding: EdgeInsets.zero,
      leading: Icon(Icons.info_outline, color: purple), title: Text(item.$1), subtitle: Text(item.$2)))),
  ]));

  void openHealthTrends() => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => Scaffold(
    appBar: AppBar(title: const Text('Health trends')),
    body: StreamBuilder<int>(stream: Stream<int>.periodic(const Duration(seconds: 1), (i) => i),
      builder: (context, snapshot) {
        final samples = List<MonitorFrame>.of(healthSamples);
        return SafeArea(child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(padding: const EdgeInsets.all(18), children: [
            heading('Health trends', '$sourceLabel readings • current session • last 60 samples'),
            if (liveTest && !connected) Text('Connection unavailable — charts show earlier samples only.', style: TextStyle(color: muted)),
            trendCard('Heart rate', 'BPM', samples.where((s) => s.has('heartRate')).map((s) => s.input.heartRate.toDouble()).toList(), purple),
            const SizedBox(height: 12),
            trendCard('Blood oxygen', '%', samples.where((s) => s.has('spo2')).map((s) => s.input.spo2.toDouble()).toList(), aqua),
            const SizedBox(height: 12),
            trendCard('Gyroscope peak', '°/s', samples.where((s) => s.has('gyro')).map((s) {
              final m = s.input.motion;
              return [m.gx.abs(), m.gy.abs(), m.gz.abs()].reduce((a,b) => a > b ? a : b);
            }).toList(), yellow),
            const SizedBox(height: 12),
            Text('Prototype readings, not medical measurements. Session samples reset when the source changes or app restarts.', style: TextStyle(color: muted)),
          ]))));
      }),
  )));

  Widget trendCard(String title, String unit, List<double> values, Color color) => card(Column(
    crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
      const SizedBox(height: 4),
      Text(values.isEmpty ? 'Awaiting sample' : '${values.last.toStringAsFixed(1)} $unit', style: TextStyle(color: color, fontSize: 24, fontWeight: FontWeight.bold)),
      const SizedBox(height: 10),
      if (values.length >= 2) ...[
        SizedBox(height: 96, child: CustomPaint(painter: TrendPainter(values, color, colors.outlineVariant))),
        const SizedBox(height: 6),
        Text('${values.length} samples • oldest to newest', style: TextStyle(color: muted)),
        Text('Min ${values.reduce((a,b) => a < b ? a : b).toStringAsFixed(1)} • Max ${values.reduce((a,b) => a > b ? a : b).toStringAsFixed(1)} $unit', style: TextStyle(color: muted)),
      ] else Text('Collecting samples…', style: TextStyle(color: muted)),
    ],
  ));

  void openDeviceInfo() => openPreview('Device information', (context, update) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      heading('VitaSense VS-001', connectionLabel),
      card(const ListTile(contentPadding: EdgeInsets.zero, leading: Icon(Icons.watch_outlined), title: Text('Device ID'), subtitle: Text('VS-001 • prototype identifier'))),
      const SizedBox(height: 12),
      card(const ListTile(contentPadding: EdgeInsets.zero, leading: Icon(Icons.nfc), title: Text('NFC pairing'), subtitle: Text('Hardware integration pending • no tag scanned'))),
      const SizedBox(height: 12),
      card(ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.wifi), title: const Text('ESP32 connection'), subtitle: Text(connectionLabel))),
      const SizedBox(height: 12),
      card(const ListTile(contentPadding: EdgeInsets.zero, leading: Icon(Icons.memory), title: Text('Firmware / TinyML'), subtitle: Text('Not deployed'))),
    ],
  ));

  Widget settings() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    heading('Settings', 'Appearance, device and notification integrations'),
    connectionCard(), const SizedBox(height: 12),
    card(SwitchListTile(contentPadding: EdgeInsets.zero,
      secondary: Icon(widget.night ? Icons.dark_mode_outlined : Icons.light_mode_outlined, color: colors.primary),
      title: const Text('Night mode'), subtitle: Text(widget.night ? 'Black and lavender theme' : 'Aqua and white theme'),
      value: widget.night, onChanged: widget.onThemeChanged)), const SizedBox(height: 12),
    card(ListTile(contentPadding: EdgeInsets.zero, leading: Icon(Icons.watch_outlined, color: mint), title: const Text('VitaSense VS-001'), subtitle: Text(connectionLabel), trailing: const Icon(Icons.chevron_right), onTap: openDeviceInfo)), const SizedBox(height: 12),
    card(ListTile(contentPadding: EdgeInsets.zero, leading: Icon(Icons.send, color: aqua), title: const Text('Emergency notifications'), subtitle: Text('$notificationChannel • preview only'), trailing: const Icon(Icons.chevron_right), onTap: openNotifications)), const SizedBox(height: 12),
    card(ListTile(contentPadding: EdgeInsets.zero, leading: Icon(Icons.pool, color: aqua), title: const Text('Lifeguard dashboard'), subtitle: const Text('Demo role preview'), trailing: const Icon(Icons.chevron_right), onTap: openLifeguard)), const SizedBox(height: 12),
    card(ListTile(contentPadding: EdgeInsets.zero, leading: Icon(Icons.admin_panel_settings_outlined, color: purple), title: const Text('Admin dashboard'), subtitle: const Text('Demo role preview'), trailing: const Icon(Icons.chevron_right), onTap: openAdmin)), const SizedBox(height: 12),
    card(const ListTile(contentPadding: EdgeInsets.zero, leading: Icon(Icons.cloud_done_outlined), title: Text('Firebase'), subtitle: Text('Offline demo • platform setup and live telemetry deferred'))),
  ]);

  Widget brandChip() => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(18),
      gradient: LinearGradient(
        colors: widget.night
            ? const [Color(0xFF17171B), Color(0xFF242430)]
            : const [Color(0xFFFFFFFF), Color(0xFFD9F6F7)],
      ),
      border: Border.all(color: colors.outlineVariant),
      boxShadow: [
        BoxShadow(
          color: (widget.night ? purple : aqua).withValues(alpha: 0.14),
          blurRadius: 18,
          offset: const Offset(0, 8),
        ),
      ],
    ),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          gradient: LinearGradient(colors: [aqua, purple]),
        ),
        child: const Icon(Icons.favorite_rounded, size: 18, color: Colors.white),
      ),
      const SizedBox(width: 10),
      Flexible(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        ShaderMask(
          shaderCallback: (bounds) => LinearGradient(colors: [aqua, purple]).createShader(bounds),
          child: const Text('VitaSense', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white, letterSpacing: 0.2)),
        ),
        Text('Smart safety monitoring · $sourceLabel', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: muted)),
      ])),
    ]),
  );

  Widget demoBadge() => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
    decoration: BoxDecoration(
      color: colors.primary.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(999),
      border: Border.all(color: colors.primary.withValues(alpha: 0.25)),
    ),
    child: Text(liveTest ? 'DEVICE TEST' : 'DEMO', style: TextStyle(color: colors.primary, fontWeight: FontWeight.bold, fontSize: 12)),
  );

  Widget themeToggle() => Container(
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(999),
      color: panel,
      border: Border.all(color: colors.outlineVariant),
      boxShadow: [
        BoxShadow(
          color: colors.primary.withValues(alpha: 0.10),
          blurRadius: 18,
          offset: const Offset(0, 8),
        ),
      ],
    ),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      _toggleOption(icon: Icons.light_mode_rounded, active: !widget.night, onTap: () => widget.onThemeChanged(false)),
      const SizedBox(width: 4),
      _toggleOption(icon: Icons.dark_mode_rounded, active: widget.night, onTap: () => widget.onThemeChanged(true)),
    ]),
  );

  Widget _toggleOption({required IconData icon, required bool active, required VoidCallback onTap}) => AnimatedContainer(
    duration: const Duration(milliseconds: 180),
    decoration: BoxDecoration(
      color: active ? colors.primary : Colors.transparent,
      borderRadius: BorderRadius.circular(999),
    ),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        child: Icon(icon, size: 18, color: active ? colors.onPrimary : muted),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      toolbarHeight: 82,
      titleSpacing: 18,
      title: brandChip(),
      actions: [
        if (MediaQuery.sizeOf(context).width >= 440) ...[demoBadge(), const SizedBox(width: 12)],
        Padding(
          padding: const EdgeInsets.only(right: 16),
          child: themeToggle(),
        ),
      ],
    ),
    body: SafeArea(child: Column(children: [
      if (pendingAlert != null) notificationBanner(pendingAlert!),
      Expanded(child: Align(alignment: Alignment.topCenter, child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 960), child: SingleChildScrollView(
          key: ValueKey(tab), padding: const EdgeInsets.all(18), child: [dashboard, aquaticPage, aiPage, history, settings][tab]())))),
    ])),
    bottomNavigationBar: NavigationBar(selectedIndex: tab, onDestinationSelected: (value) => setState(() => tab = value), destinations: const [NavigationDestination(icon: Icon(Icons.dashboard_outlined), label: 'Home'), NavigationDestination(icon: Icon(Icons.pool), label: 'Aquatic'), NavigationDestination(icon: Icon(Icons.psychology_outlined), label: 'AI'), NavigationDestination(icon: Icon(Icons.history), label: 'History'), NavigationDestination(icon: Icon(Icons.settings_outlined), label: 'Settings')]),
  );
}

class TrendPainter extends CustomPainter {
  TrendPainter(this.values, this.lineColor, this.gridColor);
  final List<double> values;
  final Color lineColor, gridColor;
  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2 || size.width <= 0 || size.height <= 0) return;
    final grid = Paint()..color = gridColor..strokeWidth = 1;
    for (var i = 0; i <= 4; i++) {
      final y = size.height * i / 4;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    final min = values.reduce((a,b) => a < b ? a : b);
    final max = values.reduce((a,b) => a > b ? a : b);
    final range = max - min;
    final path = Path();
    for (var i = 0; i < values.length; i++) {
      final x = size.width * i / (values.length - 1);
      final y = range == 0 ? size.height / 2 : 5 + (1 - (values[i] - min) / range) * (size.height - 10);
      if (i == 0) { path.moveTo(x, y); } else { path.lineTo(x, y); }
    }
    canvas.drawPath(path, Paint()..color = lineColor..style = PaintingStyle.stroke..strokeWidth = 2.5..strokeCap = StrokeCap.round..strokeJoin = StrokeJoin.round);
  }
  @override
  bool shouldRepaint(covariant TrendPainter oldDelegate) => true;
}
