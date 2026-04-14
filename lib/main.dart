import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'firebase_options.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  runApp(const HvacApp());
}

enum HvacSystemType { split, chiller, vrf }

extension HvacSystemMeta on HvacSystemType {
  String get name {
    switch (this) {
      case HvacSystemType.split:
        return 'Split System';
      case HvacSystemType.chiller:
        return 'Chiller';
      case HvacSystemType.vrf:
        return 'VRF';
    }
  }

  String get shortName {
    switch (this) {
      case HvacSystemType.split:
        return 'Split';
      case HvacSystemType.chiller:
        return 'Chiller';
      case HvacSystemType.vrf:
        return 'VRF';
    }
  }

  String get description {
    switch (this) {
      case HvacSystemType.split:
        return 'Room-level cooling and heating with indoor-outdoor unit pairs.';
      case HvacSystemType.chiller:
        return 'Centralized chilled water system for larger facilities.';
      case HvacSystemType.vrf:
        return 'Variable refrigerant flow with zone-based load control.';
    }
  }

  String get apiPath {
    switch (this) {
      case HvacSystemType.split:
        return 'split';
      case HvacSystemType.chiller:
        return 'chiller';
      case HvacSystemType.vrf:
        return 'vrf';
    }
  }

  IconData get icon {
    switch (this) {
      case HvacSystemType.split:
        return Icons.ac_unit_rounded;
      case HvacSystemType.chiller:
        return Icons.apartment_rounded;
      case HvacSystemType.vrf:
        return Icons.device_hub_rounded;
    }
  }
}

class HvacApp extends StatefulWidget {
  const HvacApp({super.key});

  @override
  State<HvacApp> createState() => _HvacAppState();
}

class _HvacAppState extends State<HvacApp> {
  Future<void> signInAnonymously() async {
    if (FirebaseAuth.instance.currentUser == null) {
      await FirebaseAuth.instance.signInAnonymously();
    }
  }

  @override
  void initState() {
    super.initState();
    signInAnonymously();
  }

  @override
  Widget build(BuildContext context) {
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF0F4C5C),
        brightness: Brightness.light,
      ),
      scaffoldBackgroundColor: const Color(0xFFF3F6FA),
      fontFamily: 'sans-serif',
    );

    return MaterialApp(
      title: 'HVAC Dashboard',
      debugShowCheckedModeBanner: false,
      theme: base.copyWith(
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.transparent,
          foregroundColor: Color(0xFF0F172A),
          elevation: 0,
          scrolledUnderElevation: 0,
        ),
        cardTheme: CardThemeData(
          elevation: 0,
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: Color(0xFFE2E8F0)),
          ),
        ),
        textTheme: base.textTheme.copyWith(
          headlineMedium: base.textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.w800,
            letterSpacing: -0.6,
            color: const Color(0xFF0F172A),
          ),
          titleMedium: base.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
            color: const Color(0xFF0F172A),
          ),
          titleSmall: base.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w600,
            color: const Color(0xFF334155),
          ),
          bodyMedium: base.textTheme.bodyMedium?.copyWith(
            color: const Color(0xFF475569),
            height: 1.35,
          ),
        ),
      ),
      home: const SystemSelectionScreen(),
    );
  }
}

class SystemSelectionScreen extends StatelessWidget {
  const SystemSelectionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final systems = HvacSystemType.values;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'HVAC Control Center',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final columns = width >= 1100 ? 3 : width >= 760 ? 2 : 1;

          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1200),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Select HVAC System', style: Theme.of(context).textTheme.headlineMedium),
                    const SizedBox(height: 8),
                    Text(
                      'Choose which system you want to monitor before opening the dashboard.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 18),
                    GridView.count(
                      crossAxisCount: columns,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      childAspectRatio: width >= 760 ? 1.35 : 1.2,
                      children: systems
                          .map(
                            (type) => _SystemTypeCard(
                              type: type,
                              onTap: () {
                                Navigator.of(context).pushReplacement(
                                  MaterialPageRoute<void>(
                                    builder: (_) => DashboardScreen(systemType: type),
                                  ),
                                );
                              },
                            ),
                          )
                          .toList(),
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
}

class _SystemTypeCard extends StatelessWidget {
  const _SystemTypeCard({
    required this.type,
    required this.onTap,
  });

  final HvacSystemType type;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFE6F2F5),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(type.icon, color: const Color(0xFF0F4C5C)),
              ),
              const SizedBox(height: 12),
              Text(type.name, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 6),
              Text(
                type.description,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontSize: 13,
                    ),
              ),
              const Spacer(),
              const Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    'Open Dashboard',
                    style: TextStyle(
                      color: Color(0xFF0F4C5C),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  SizedBox(width: 4),
                  Icon(Icons.arrow_forward_rounded, size: 18, color: Color(0xFF0F4C5C)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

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
  bool isSystemOn = false;
  double temperature = 0;
  double voltage = 0;
  String status = 'OFF';
  DateTime lastUpdated = DateTime.now();
  bool acOn = false;
  bool fanOn = false;
  bool heaterOn = false;
  final List<double> history = [];

  final DatabaseReference tempRef =
      FirebaseDatabase.instance.ref('hvac/data/temperature');
  final DatabaseReference voltageRef =
      FirebaseDatabase.instance.ref('hvac/data/voltage');
  final DatabaseReference statusRef =
      FirebaseDatabase.instance.ref('hvac/data/status');

  final DatabaseReference acRef = FirebaseDatabase.instance.ref('hvac/commands/ac');
  final DatabaseReference fanRef = FirebaseDatabase.instance.ref('hvac/commands/fan');
  final DatabaseReference heaterRef = FirebaseDatabase.instance.ref('hvac/commands/heater');

  final List<StreamSubscription<DatabaseEvent>> _subscriptions = [];

  @override
  void initState() {
    super.initState();
    listenToFirebase();
  }

  @override
  void dispose() {
    for (final sub in _subscriptions) {
      sub.cancel();
    }
    super.dispose();
  }

  void listenToFirebase() {
    _subscriptions.add(
      tempRef.onValue.listen((event) {
        if (event.snapshot.value != null) {
          temperature = double.tryParse(event.snapshot.value.toString()) ?? temperature;
          history.add(temperature);
          if (history.length > 8) {
            history.removeAt(0);
          }
          lastUpdated = DateTime.now();
          setState(() {});
        }
      }),
    );

    _subscriptions.add(
      voltageRef.onValue.listen((event) {
        if (event.snapshot.value != null) {
          voltage = double.tryParse(event.snapshot.value.toString()) ?? voltage;
          lastUpdated = DateTime.now();
          setState(() {});
        }
      }),
    );

    _subscriptions.add(
      statusRef.onValue.listen((event) {
        if (event.snapshot.value != null) {
          status = event.snapshot.value.toString();
          isSystemOn = status.toUpperCase() == 'ON';
          lastUpdated = DateTime.now();
          setState(() {});
        }
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () {
            Navigator.of(context).pushReplacement(
              MaterialPageRoute<void>(
                builder: (_) => const SystemSelectionScreen(),
              ),
            );
          },
        ),
        title: Text(
          '${widget.systemType.shortName} Dashboard',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: const [],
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
                      currentTemp: temperature,
                      voltage: voltage,
                      isSystemOn: isSystemOn,
                      lastUpdated: lastUpdated,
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
                          value: '${temperature.toStringAsFixed(1)} C',
                          icon: Icons.thermostat_rounded,
                          accent: const Color(0xFFEA580C),
                          trendLabel: _temperatureTrendLabel(history),
                        ),
                        MetricCard(
                          title: 'Voltage',
                          value: '${voltage.toStringAsFixed(1)} V',
                          icon: Icons.bolt,
                          accent: const Color(0xFF0284C7),
                          trendLabel: 'Live reading',
                        ),
                        StatusCard(
                          isOn: isSystemOn,
                          statusText: status,
                          acOn: acOn,
                          fanOn: fanOn,
                          heaterOn: heaterOn,
                          onSystemToggle: _toggleSystem,
                          onAcToggle: (value) => _setCommand(acRef, value, (v) => acOn = v),
                          onFanToggle: (value) => _setCommand(fanRef, value, (v) => fanOn = v),
                          onHeaterToggle: (value) =>
                              _setCommand(heaterRef, value, (v) => heaterOn = v),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _ChartCard(
                      history: history,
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

  void _toggleSystem(bool value) {
    statusRef.set(value ? 'ON' : 'OFF');
    setState(() {
      isSystemOn = value;
      status = value ? 'ON' : 'OFF';
    });
  }

  void _setCommand(
    DatabaseReference ref,
    bool value,
    void Function(bool) onLocalUpdate,
  ) {
    ref.set(value ? 1 : 0);
    setState(() {
      onLocalUpdate(value);
    });
  }
}

class _OverviewBanner extends StatelessWidget {
  const _OverviewBanner({
    required this.systemType,
    required this.currentTemp,
    required this.voltage,
    required this.isSystemOn,
    required this.lastUpdated,
  });

  final HvacSystemType systemType;
  final double currentTemp;
  final double voltage;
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
                  '${systemType.name} Overview',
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
