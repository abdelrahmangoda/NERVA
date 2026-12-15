import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../../app_scope.dart';
import '../../models/telemetry.dart';
import '../../theme/app_theme.dart';

enum TiltLevel { unavailable, normal, tilted, critical }

class OrientationAssessment {
  const OrientationAssessment({
    required this.level,
    required this.label,
    this.pitchDeg = 0,
    this.rollDeg = 0,
    this.gyroSpeed = 0,
  });

  final TiltLevel level;
  final String label;
  final double pitchDeg;
  final double rollDeg;
  final double gyroSpeed;
}

OrientationAssessment assessOrientation(
  MotionSample? motion, {
  (double x, double y, double z)? refGravity,
}) {
  final accel = motion?.accel;
  final gyro = motion?.gyro;
  if (accel == null && gyro == null) {
    return const OrientationAssessment(
      level: TiltLevel.unavailable,
      label: 'No data',
    );
  }

  double pitch = 0;
  double roll = 0;
  if (accel != null) {
    var vx = accel.x;
    var vy = accel.y;
    var vz = accel.z;
    final vLen = math.sqrt(vx * vx + vy * vy + vz * vz);
    if (vLen > 1e-6) {
      vx /= vLen;
      vy /= vLen;
      vz /= vLen;
      if (refGravity != null) {
        // Rotate unit vector v by the shortest arc from refGravity -> (0, 0, 1).
        final ux = refGravity.$1, uy = refGravity.$2, uz = refGravity.$3;
        final c = uz; // dot(u, (0,0,1))
        if (c < -0.9999) {
          vy = -vy;
          vz = -vz;
        } else {
          // k = u x (0,0,1) = (uy, -ux, 0)
          final kx = uy, ky = -ux;
          // k x v = (-kx*vz, kx*vz? wait: (ky*vz - 0, 0 - kx*vz, kx*vy - ky*vx))
          final kxvX = ky * vz;
          final kxvY = -kx * vz;
          final kxvZ = kx * vy - ky * vx;
          final kxkxvX = ky * kxvZ;
          final kxkxvY = -kx * kxvZ;
          final kxkxvZ = kx * kxvY - ky * kxvX;
          final factor = 1.0 / (1.0 + c);
          vx = vx + kxvX + factor * kxkxvX;
          vy = vy + kxvY + factor * kxkxvY;
          vz = vz + kxvZ + factor * kxkxvZ;
        }
      }
      roll = math.atan2(vy, vz) * 180 / math.pi;
      pitch = math.atan2(-vx, math.sqrt(vy * vy + vz * vz)) * 180 / math.pi;
    }
  }

  final speed = gyro == null
      ? 0.0
      : math.sqrt(gyro.x * gyro.x + gyro.y * gyro.y + gyro.z * gyro.z);
  final maxTilt = math.max(pitch.abs(), roll.abs());

  if (maxTilt > 65 || speed > 250) {
    return OrientationAssessment(
      level: TiltLevel.critical,
      label: 'Critical Tilt',
      pitchDeg: pitch,
      rollDeg: roll,
      gyroSpeed: speed,
    );
  }
  if (maxTilt >= 45 || speed >= 150) {
    return OrientationAssessment(
      level: TiltLevel.tilted,
      label: 'Tilted',
      pitchDeg: pitch,
      rollDeg: roll,
      gyroSpeed: speed,
    );
  }
  return OrientationAssessment(
    level: TiltLevel.normal,
    label: 'Normal',
    pitchDeg: pitch,
    rollDeg: roll,
    gyroSpeed: speed,
  );
}

/// Interactive/live 3D device orientation preview driven by accel + gyro.
class Gyro3DView extends StatefulWidget {
  const Gyro3DView({
    super.key,
    required this.motion,
    this.compact = false,
  });

  final MotionSample? motion;
  final bool compact;

  /// Shared normalized reference gravity vector for zeroing any mounting angle.
  static final ValueNotifier<(double x, double y, double z)?> calibration =
      ValueNotifier(null);

  @override
  State<Gyro3DView> createState() => _Gyro3DViewState();
}

class _Gyro3DViewState extends State<Gyro3DView> {
  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<(double x, double y, double z)?>(
      valueListenable: Gyro3DView.calibration,
      builder: (context, refGravity, _) {
        final palette = context.palette;
        final info = assessOrientation(widget.motion, refGravity: refGravity);
        final calibratedPitch = info.pitchDeg;
        final calibratedRoll = info.rollDeg;
        final level = info.level;
        final label = info.label;

        final statusColor = switch (level) {
          TiltLevel.normal => const Color(0xFF22C55E),
          TiltLevel.tilted => const Color(0xFFF59E0B),
          TiltLevel.critical => palette.emergencyFill,
          TiltLevel.unavailable => palette.muted,
        };

        final pitchRad = calibratedPitch * math.pi / 180;
        final rollRad = calibratedRoll * math.pi / 180;

        final canvas = TweenAnimationBuilder<double>(
          tween: Tween(end: pitchRad),
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOutCubic,
          builder: (context, animPitch, _) => TweenAnimationBuilder<double>(
            tween: Tween(end: rollRad),
            duration: const Duration(milliseconds: 350),
            curve: Curves.easeOutCubic,
            builder: (context, animRoll, _) => RepaintBoundary(
              child: CustomPaint(
                painter: _Cube3DPainter(
                  pitch: animPitch,
                  roll: animRoll,
                  accent: statusColor,
                  cardColor: palette.card,
                  lineColor: palette.text,
                  muted: palette.muted,
                  unavailable: level == TiltLevel.unavailable,
                ),
              ),
            ),
          ),
        );

        if (widget.compact) {
          return SizedBox(
            width: 44,
            height: 44,
            child: Stack(
              children: [
                Positioned.fill(child: canvas),
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: statusColor,
                      border: Border.all(color: palette.card, width: 1.2),
                    ),
                  ),
                ),
              ],
            ),
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Text(
                  '3D Orientation',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: palette.text,
                  ),
                ),
                const Spacer(),
                if (level != TiltLevel.unavailable) ...[
                  TextButton.icon(
                    onPressed: () {
                      final a = widget.motion?.accel;
                      if (a != null) {
                        final len = math.sqrt(a.x * a.x + a.y * a.y + a.z * a.z);
                        if (len > 1e-6) {
                          Gyro3DView.calibration.value = (
                            a.x / len,
                            a.y / len,
                            a.z / len,
                          );
                        }
                      }
                      final monitor = AppScope.of(context).monitor;
                      if (monitor.deviceSelected) {
                        final uri = Uri.parse(
                          monitor.endpoint,
                        ).resolve('/api/calibrate');
                        unawaited(
                          http.post(uri).catchError((_) => http.Response('', 500)),
                        );
                      }
                    },
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    icon: const Icon(Icons.exposure_zero, size: 15),
                    label: const Text('Zero', style: TextStyle(fontSize: 11)),
                  ),
                  const SizedBox(width: 6),
                ],
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: statusColor,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        label,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: statusColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              height: 185,
              decoration: BoxDecoration(
                color: palette.border.withValues(alpha: 0.22),
                borderRadius: BorderRadius.circular(14),
              ),
              child: canvas,
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                _AngleReadout(
                  label: 'Pitch',
                  value: level == TiltLevel.unavailable
                      ? '—'
                      : '${calibratedPitch.toStringAsFixed(1)}°',
                ),
                _AngleReadout(
                  label: 'Roll',
                  value: level == TiltLevel.unavailable
                      ? '—'
                      : '${calibratedRoll.toStringAsFixed(1)}°',
                ),
                _AngleReadout(
                  label: 'Rotation',
                  value: level == TiltLevel.unavailable
                      ? '—'
                      : '${info.gyroSpeed.toStringAsFixed(1)} °/s',
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _AngleReadout extends StatelessWidget {
  const _AngleReadout({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Expanded(
      child: Column(
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 11, color: palette.muted),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: palette.text,
            ),
          ),
        ],
      ),
    );
  }
}

class _Vec3 {
  const _Vec3(this.x, this.y, this.z);
  final double x, y, z;
}

class _Cube3DPainter extends CustomPainter {
  const _Cube3DPainter({
    required this.pitch,
    required this.roll,
    required this.accent,
    required this.cardColor,
    required this.lineColor,
    required this.muted,
    required this.unavailable,
  });

  final double pitch;
  final double roll;
  final Color accent;
  final Color cardColor;
  final Color lineColor;
  final Color muted;
  final bool unavailable;

  _Vec3 _rotate(_Vec3 p) {
    // Straight-on front camera with slight top-down angle so 0° sits completely horizontal.
    const basePitch = 0.48;
    const baseYaw = 0.0;

    // 1. Apply device roll (Z-axis) and pitch (X-axis).
    final cr = math.cos(roll), sr = math.sin(roll);
    final x1 = p.x * cr - p.y * sr;
    final y1 = p.x * sr + p.y * cr;
    final z1 = p.z;

    final cp = math.cos(pitch), sp = math.sin(pitch);
    final x2 = x1;
    final y2 = y1 * cp - z1 * sp;
    final z2 = y1 * sp + z1 * cp;

    // 2. Apply fixed camera view.
    final cy = math.cos(baseYaw), sy = math.sin(baseYaw);
    final x3 = x2 * cy + z2 * sy;
    final y3 = y2;
    final z3 = -x2 * sy + z2 * cy;

    final cb = math.cos(basePitch), sb = math.sin(basePitch);
    return _Vec3(
      x3,
      y3 * cb - z3 * sb,
      y3 * sb + z3 * cb,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final scale = math.min(size.width, size.height) * 0.34;

    // Wearable/watch-shaped box (wider X, flatter Y, longer Z).
    const w = 1.05;
    const h = 0.34;
    const d = 1.25;

    final raw = const [
      _Vec3(-w, -h, -d),
      _Vec3(w, -h, -d),
      _Vec3(w, h, -d),
      _Vec3(-w, h, -d),
      _Vec3(-w, -h, d),
      _Vec3(w, -h, d),
      _Vec3(w, h, d),
      _Vec3(-w, h, d),
    ];

    final pts = raw.map(_rotate).toList();
    Offset project(_Vec3 v) {
      final perspective = 4.2 / (4.2 - v.z);
      return Offset(cx + v.x * scale * perspective, cy + v.y * scale * perspective);
    }

    final projected = pts.map(project).toList();

    // 6 faces: [indices, color]
    final faces = <(List<int>, Color)>[
      ([0, 1, 5, 4], unavailable ? muted.withValues(alpha: 0.3) : accent.withValues(alpha: 0.85)), // top
      ([3, 2, 6, 7], cardColor.withValues(alpha: 0.9)), // bottom
      ([4, 5, 6, 7], accent.withValues(alpha: 0.45)), // front
      ([0, 1, 2, 3], accent.withValues(alpha: 0.25)), // back
      ([0, 3, 7, 4], accent.withValues(alpha: 0.35)), // left
      ([1, 2, 6, 5], accent.withValues(alpha: 0.55)), // right
    ];

    // Sort back-to-front by average Z.
    faces.sort((a, b) {
      final za = a.$1.fold<double>(0, (s, i) => s + pts[i].z) / 4;
      final zb = b.$1.fold<double>(0, (s, i) => s + pts[i].z) / 4;
      return za.compareTo(zb);
    });

    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = lineColor.withValues(alpha: unavailable ? 0.3 : 0.65);

    for (final face in faces) {
      final path = Path()
        ..moveTo(projected[face.$1[0]].dx, projected[face.$1[0]].dy);
      for (var i = 1; i < 4; i++) {
        path.lineTo(projected[face.$1[i]].dx, projected[face.$1[i]].dy);
      }
      path.close();
      canvas.drawPath(path, Paint()..color = face.$2);
      canvas.drawPath(path, stroke);
    }

    // Draw forward arrow on the top face so orientation is immediately clear.
    final tail = project(_rotate(const _Vec3(0, -h - 0.02, -0.45)));
    final tip = project(_rotate(const _Vec3(0, -h - 0.02, 0.65)));
    canvas.drawLine(
      tail,
      tip,
      Paint()
        ..color = Colors.white.withValues(alpha: unavailable ? 0.4 : 0.95)
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(
      tip,
      2.6,
      Paint()..color = Colors.white.withValues(alpha: unavailable ? 0.4 : 0.95),
    );
  }

  @override
  bool shouldRepaint(_Cube3DPainter old) =>
      old.pitch != pitch ||
      old.roll != roll ||
      old.accent != accent ||
      old.unavailable != unavailable;
}
