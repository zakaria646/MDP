import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/hvac_system_type.dart';
import '../services/firebase_hvac_service.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({
    super.key,
    required this.systemType,
  });

  final HvacSystemType systemType;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  late final FirebaseHvacService _service;
  late HvacLiveData _liveData;

  StreamSubscription<double>? _temperatureSub;
  StreamSubscription<double>? _voltageSub;
  StreamSubscription<double>? _co2Sub;
  StreamSubscription<String>? _statusSub;

  bool acOn = false;
  bool fanOn = false;
  bool heaterOn = false;

  @override
  void initState() {
    super.initState();
    _service = FirebaseHvacService(widget.systemType);
    _liveData = _service.initialDataFor(widget.systemType);
    unawaited(_connect());
  }

  Future<void> _connect() async {
    await _service.ensureAnonymousSignIn();
    if (!mounted) return;

    _temperatureSub = _service.temperatureStream().listen((value) {
      if (!mounted) return;
      final updatedHistory = [..._liveData.history, value];
      if (updatedHistory.length > 8) {
        updatedHistory.removeRange(0, updatedHistory.length - 8);
      }
      setState(() {
        _liveData = _liveData.copyWith(
          temperature: value,
          lastUpdated: DateTime.now(),
          history: updatedHistory,
        );
      });
    });

    _voltageSub = _service.voltageStream().listen((value) {
      if (!mounted) return;
      setState(() {
        _liveData = _liveData.copyWith(
          voltage: value,
          lastUpdated: DateTime.now(),
        );
      });
    });

    _co2Sub = _service.co2Stream().listen((value) {
      if (!mounted) return;
      setState(() {
        _liveData = _liveData.copyWith(
          co2: value,
          lastUpdated: DateTime.now(),
        );
      });
    });

    _statusSub = _service.statusStream().listen((value) {
      if (!mounted) return;
      setState(() {
        _liveData = _liveData.copyWith(
          status: value,
          lastUpdated: DateTime.now(),
        );
      });
    });
  }

  @override
  void dispose() {
    _temperatureSub?.cancel();
    _voltageSub?.cancel();
    _co2Sub?.cancel();
    _statusSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isSystemOn = _liveData.status.toUpperCase() == 'ON';

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () {
            Navigator.of(context).pop();
          },
        ),
        title: Text(
          '${widget.systemType.shortName} Dashboard',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final columns = width >= 1100 ? 3 : width >= 760 ? 2 : 1;
          final chartHeight = width >= 760 ? 300.0 : 220.0;

          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1200),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _OverviewBanner(
                      systemType: widget.systemType,
                      currentTemp: _liveData.temperature,
                      voltage: _liveData.voltage,
                      co2: _liveData.co2,
                      isSystemOn: isSystemOn,
                      lastUpdated: _liveData.lastUpdated,
                    ),
                    const SizedBox(height: 16),
                    GridView.count(
                      crossAxisCount: columns,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      childAspectRatio: width >= 760 ? 1.7 : 1.45,
                      children: [
                        MetricCard(
                          title: 'Current Temperature',
                          value: '${_liveData.temperature.toStringAsFixed(1)} C',
                          icon: Icons.thermostat_rounded,
                          accent: const Color(0xFFEA580C),
                          trendLabel: _temperatureTrendLabel(_liveData.history),
                        ),
                        MetricCard(
                          title: 'Voltage',
                          value: '${_liveData.voltage.toStringAsFixed(1)} V',
                          icon: Icons.bolt,
                          accent: const Color(0xFF0284C7),
                          trendLabel: 'Live reading',
                        ),
                        MetricCard(
                          title: 'CO2 Level',
                          value: '${_liveData.co2.toStringAsFixed(0)} ppm',
                          icon: Icons.air_rounded,
                          accent: const Color(0xFF7C3AED),
                          trendLabel: _co2TrendLabel(_liveData.co2),
                        ),
                        StatusCard(
                          isOn: isSystemOn,
                          statusText: _liveData.status,
                          acOn: acOn,
                          fanOn: fanOn,
                          heaterOn: heaterOn,
                          onSystemToggle: _toggleSystem,
                          onAcToggle: (value) => _setCommand(_service.setAc, value, (v) => acOn = v),
                          onFanToggle: (value) => _setCommand(_service.setFan, value, (v) => fanOn = v),
                          onHeaterToggle: (value) =>
                              _setCommand(_service.setHeater, value, (v) => heaterOn = v),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _ChartCard(
                      history: _liveData.history,
                      chartHeight: chartHeight,
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  String _temperatureTrendLabel(List<double> values) {
    if (values.length < 2) return 'No trend data';
    final delta = values.last - values[values.length - 2];
    final sign = delta >= 0 ? '+' : '';
    return '$sign${delta.toStringAsFixed(1)} C vs last hour';
  }

  String _co2TrendLabel(double co2) {
    if (co2 < 800) return 'Good air quality';
    if (co2 < 1200) return 'Moderate air quality';
    return 'Ventilation needed';
  }

  void _toggleSystem(bool value) {
    unawaited(_service.setSystemEnabled(value));
    setState(() {
      _liveData = _liveData.copyWith(status: value ? 'ON' : 'OFF');
    });
  }

  void _setCommand(
    Future<void> Function(bool enabled) command,
    bool value,
    void Function(bool) updateLocal,
  ) {
    unawaited(command(value));
    setState(() {
      updateLocal(value);
    });
  }
}

class _OverviewBanner extends StatelessWidget {
  const _OverviewBanner({
    required this.systemType,
    required this.currentTemp,
    required this.voltage,
    required this.co2,
    required this.isSystemOn,
    required this.lastUpdated,
  });

  final HvacSystemType systemType;
  final double currentTemp;
  final double voltage;
  final double co2;
  final bool isSystemOn;
  final DateTime lastUpdated;

  @override
  Widget build(BuildContext context) {
    final day = DateTime.now();
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec'
    ];
    final dateLabel = '${months[day.month - 1]} ${day.day}, ${day.year}';

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          colors: [Color(0xFF0F4C5C), Color(0xFF1D728A)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x3D0F4C5C),
            blurRadius: 18,
            offset: Offset(0, 8),
          ),
        ],
      ),
      padding: const EdgeInsets.all(18),
      child: Wrap(
        spacing: 14,
        runSpacing: 14,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${systemType.displayName} Overview',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Live operating status for your HVAC environment',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: const Color(0xFFE2E8F0),
                      ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0x26FFFFFF),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0x40FFFFFF)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.event_note_rounded, color: Colors.white, size: 18),
                const SizedBox(width: 8),
                Text(
                  '$dateLabel - ${lastUpdated.hour.toString().padLeft(2, '0')}:${lastUpdated.minute.toString().padLeft(2, '0')}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 14),
                Text(
                  isSystemOn ? 'System ON' : 'System OFF',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _KpiChip(
                icon: Icons.thermostat,
                label: '${currentTemp.toStringAsFixed(1)} C',
              ),
              _KpiChip(
                icon: Icons.bolt,
                label: '${voltage.toStringAsFixed(1)} V',
              ),
              _KpiChip(
                icon: Icons.air_rounded,
                label: '${co2.toStringAsFixed(0)} ppm',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _KpiChip extends StatelessWidget {
  const _KpiChip({
    required this.icon,
    required this.label,
  });

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: const Color(0x22FFFFFF),
        border: Border.all(color: const Color(0x4DFFFFFF)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: Colors.white),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class MetricCard extends StatelessWidget {
  const MetricCard({
    super.key,
    required this.title,
    required this.value,
    required this.icon,
    required this.accent,
    required this.trendLabel,
  });

  final String title;
  final String value;
  final IconData icon;
  final Color accent;
  final String trendLabel;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(child: Text(title, style: Theme.of(context).textTheme.titleSmall)),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: accent.withAlpha(25),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: accent, size: 20),
                ),
              ],
            ),
            const Spacer(),
            Text(
              value,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF0F172A),
                  ),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Text(
                trendLabel,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF475569),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class StatusCard extends StatelessWidget {
  const StatusCard({
    super.key,
    required this.isOn,
    required this.statusText,
    required this.acOn,
    required this.fanOn,
    required this.heaterOn,
    required this.onSystemToggle,
    required this.onAcToggle,
    required this.onFanToggle,
    required this.onHeaterToggle,
  });

  final bool isOn;
  final String statusText;
  final bool acOn;
  final bool fanOn;
  final bool heaterOn;
  final ValueChanged<bool> onSystemToggle;
  final ValueChanged<bool> onAcToggle;
  final ValueChanged<bool> onFanToggle;
  final ValueChanged<bool> onHeaterToggle;

  @override
  Widget build(BuildContext context) {
    final tone = isOn ? const Color(0xFF15803D) : const Color(0xFFB91C1C);
    final bg = isOn ? const Color(0xFFF0FDF4) : const Color(0xFFFEF2F2);

    return Card(
      color: bg,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('System Status', style: Theme.of(context).textTheme.titleSmall),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: tone.withAlpha(22),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      isOn ? 'ACTIVE' : 'STANDBY',
                      style: TextStyle(
                        fontSize: 11,
                        color: tone,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                statusText,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      color: tone,
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const SizedBox(height: 10),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  isOn ? 'Cooling cycle enabled' : 'System paused',
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                ),
                value: isOn,
                onChanged: onSystemToggle,
                activeColor: tone,
              ),
              const Divider(height: 20),
              _CommandToggle(
                label: 'AC',
                value: acOn,
                onChanged: onAcToggle,
              ),
              _CommandToggle(
                label: 'Fan',
                value: fanOn,
                onChanged: onFanToggle,
              ),
              _CommandToggle(
                label: 'Heater',
                value: heaterOn,
                onChanged: onHeaterToggle,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CommandToggle extends StatelessWidget {
  const _CommandToggle({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return SwitchListTile.adaptive(
      contentPadding: EdgeInsets.zero,
      title: Text(
        label,
        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
      ),
      value: value,
      onChanged: onChanged,
    );
  }
}

class _ChartCard extends StatelessWidget {
  const _ChartCard({
    required this.history,
    required this.chartHeight,
  });

  final List<double> history;
  final double chartHeight;

  @override
  Widget build(BuildContext context) {
    final safeHistory = history.isEmpty ? const [0.0] : history;
    final minTemp = safeHistory.reduce(math.min);
    final maxTemp = safeHistory.reduce(math.max);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Temperature History', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 3),
            Text(
              'Placeholder chart for the last 8 hours',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: const Color(0xFF64748B),
                  ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                _LegendChip(
                  color: const Color(0xFF0EA5E9),
                  label: 'Indoor temperature',
                ),
                const SizedBox(width: 10),
                Text(
                  'Range: ${minTemp.toStringAsFixed(1)} C - ${maxTemp.toStringAsFixed(1)} C',
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF64748B),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              height: chartHeight,
              width: double.infinity,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                color: const Color(0xFFF8FAFC),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 24),
              child: CustomPaint(
                painter: TemperatureChartPainter(safeHistory),
              ),
            ),
            const SizedBox(height: 8),
            const Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('8h ago', style: TextStyle(fontSize: 12, color: Color(0xFF64748B))),
                Text('Now', style: TextStyle(fontSize: 12, color: Color(0xFF64748B))),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _LegendChip extends StatelessWidget {
  const _LegendChip({
    required this.color,
    required this.label,
  });

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Color(0xFF334155),
            ),
          ),
        ],
      ),
    );
  }
}

class TemperatureChartPainter extends CustomPainter {
  const TemperatureChartPainter(this.values);

  final List<double> values;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;

    final chartArea = Rect.fromLTWH(0, 0, size.width, size.height - 6);

    final gridPaint = Paint()
      ..color = const Color(0xFFDCE4ED)
      ..strokeWidth = 1;
    for (var i = 0; i <= 4; i++) {
      final y = chartArea.height * i / 4;
      canvas.drawLine(Offset(0, y), Offset(chartArea.width, y), gridPaint);
    }

    final minVal = values.reduce(math.min);
    final maxVal = values.reduce(math.max);
    final range = (maxVal - minVal).abs() < 0.001 ? 1.0 : maxVal - minVal;
    final stepX = chartArea.width / (values.length - 1);

    final points = List<Offset>.generate(values.length, (index) {
      final normalized = (values[index] - minVal) / range;
      final y = chartArea.height - (normalized * (chartArea.height - 28)) - 14;
      return Offset(stepX * index, y);
    });

    final smoothPath = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length; i++) {
      final previous = points[i - 1];
      final current = points[i];
      final control = Offset((previous.dx + current.dx) / 2, previous.dy);
      final control2 = Offset((previous.dx + current.dx) / 2, current.dy);
      smoothPath.cubicTo(control.dx, control.dy, control2.dx, control2.dy, current.dx, current.dy);
    }

    final areaPath = Path.from(smoothPath)
      ..lineTo(points.last.dx, chartArea.height)
      ..lineTo(points.first.dx, chartArea.height)
      ..close();

    canvas.drawPath(
      areaPath,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0x7A38BDF8), Color(0x0838BDF8)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(chartArea),
    );

    canvas.drawPath(
      smoothPath,
      Paint()
        ..color = const Color(0xFF0EA5E9)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    final pointFill = Paint()..color = const Color(0xFF0284C7);
    final halo = Paint()
      ..color = const Color(0x330284C7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    for (final point in points) {
      canvas.drawCircle(point, 3.4, pointFill);
      canvas.drawCircle(point, 6.5, halo);
    }
  }

  @override
  bool shouldRepaint(covariant TemperatureChartPainter oldDelegate) {
    return oldDelegate.values != values;
  }
}
