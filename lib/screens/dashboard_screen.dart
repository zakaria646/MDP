import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/hvac_system_type.dart';
import '../core/vrf_room.dart';
import '../services/firebase_hvac_service.dart';
import '../widgets/theme_mode_menu_button.dart';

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
  final List<StreamSubscription<bool>> _roomFaultSubs = [];
  final List<StreamSubscription<String>> _roomErrorSubs = [];

  bool acOn = false;
  bool fanOn = false;
  bool heaterOn = false;
  final Map<String, List<bool>> _vrfRoomStates = {};
  final Map<String, List<bool>> _vrfRoomFaults = {};
  final Map<String, List<String>> _vrfRoomErrors = {};

  @override
  void initState() {
    super.initState();
    _service = FirebaseHvacService(widget.systemType);
    _liveData = _service.initialDataFor(widget.systemType);
    if (widget.systemType == HvacSystemType.vrf) {
      for (final room in vrfRooms) {
        _vrfRoomStates[room.id] = List<bool>.filled(room.unitCount, false);
        _vrfRoomFaults[room.id] = List<bool>.filled(room.unitCount, false);
        _vrfRoomErrors[room.id] = List<String>.filled(room.unitCount, '');
      }
    }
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

    if (widget.systemType == HvacSystemType.vrf) {
      for (final room in vrfRooms) {
        for (var unitIndex = 1; unitIndex <= room.unitCount; unitIndex++) {
          _roomFaultSubs.add(
            _service.roomUnitFaultStream(room.id, unitIndex).listen((isFaulted) {
              if (!mounted) return;
              setState(() {
                _vrfRoomFaults[room.id]![unitIndex - 1] = isFaulted;
              });
            }),
          );
          _roomErrorSubs.add(
            _service.roomUnitErrorStream(room.id, unitIndex).listen((error) {
              if (!mounted) return;
              setState(() {
                _vrfRoomErrors[room.id]![unitIndex - 1] = error;
              });
            }),
          );
        }
      }
    }
  }

  @override
  void dispose() {
    _temperatureSub?.cancel();
    _voltageSub?.cancel();
    _co2Sub?.cancel();
    _statusSub?.cancel();
    for (final sub in _roomFaultSubs) {
      sub.cancel();
    }
    for (final sub in _roomErrorSubs) {
      sub.cancel();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isSystemOn = _liveData.status.toUpperCase() == 'ON';
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final faultCount = widget.systemType == HvacSystemType.vrf
        ? _vrfRoomFaults.values.expand((faults) => faults).where((fault) => fault).length
        : 0;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          '${widget.systemType.shortName} Dashboard',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          const ThemeModeMenuButton(),
          const SizedBox(width: 8),
        ],
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: isDark
                ? const [Color(0xFF0B1220), Color(0xFF111827)]
                : const [Color(0xFFF5F7FB), Color(0xFFF0F7FA)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final columns = width >= 1200 ? 3 : width >= 760 ? 2 : 1;
            final chartHeight = width >= 760 ? 320.0 : 240.0;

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
                        faultCount: faultCount,
                        isSystemOn: isSystemOn,
                        lastUpdated: _liveData.lastUpdated,
                      ),
                      const SizedBox(height: 18),
                      const _SectionHeader(
                        title: 'Live Metrics',
                        subtitle: 'Key environmental readings from Firebase in real time.',
                      ),
                      const SizedBox(height: 12),
                      GridView.count(
                        crossAxisCount: columns,
                        crossAxisSpacing: 14,
                        mainAxisSpacing: 14,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        childAspectRatio: width >= 760 ? 1.52 : 1.38,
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
                            showAuxiliaryControls: widget.systemType != HvacSystemType.vrf,
                            onSystemToggle: _toggleSystem,
                            onAcToggle: (value) =>
                                _setCommand(_service.setAc, value, (v) => acOn = v),
                            onFanToggle: (value) =>
                                _setCommand(_service.setFan, value, (v) => fanOn = v),
                            onHeaterToggle: (value) =>
                                _setCommand(_service.setHeater, value, (v) => heaterOn = v),
                          ),
                        ],
                      ),
                      if (widget.systemType == HvacSystemType.vrf) ...[
                        const SizedBox(height: 18),
                        const _SectionHeader(
                          title: 'VRF Rooms',
                          subtitle: 'Control each room independently, including fault status.',
                        ),
                        const SizedBox(height: 12),
                          VrfRoomControlPanel(
                            rooms: vrfRooms,
                            roomStates: _vrfRoomStates,
                            roomFaults: _vrfRoomFaults,
                            roomErrors: _vrfRoomErrors,
                            onToggle: _toggleVrfRoomUnit,
                            onToggleAll: _toggleVrfRoom,
                          ),
                      ],
                      const SizedBox(height: 18),
                      const _SectionHeader(
                        title: 'Temperature History',
                        subtitle: 'A short moving window of the most recent live readings.',
                      ),
                      const SizedBox(height: 12),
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

  void _toggleVrfRoomUnit({
    required String roomId,
    required int unitIndex,
    required bool enabled,
  }) {
    unawaited(
      _service.setRoomUnit(
        roomId: roomId,
        unitIndex: unitIndex,
        enabled: enabled,
      ),
    );
    setState(() {
      _vrfRoomStates[roomId]![unitIndex - 1] = enabled;
    });
  }

  void _toggleVrfRoom({
    required String roomId,
    required int unitCount,
    required bool enabled,
  }) {
    for (var i = 1; i <= unitCount; i++) {
      unawaited(
        _service.setRoomUnit(
          roomId: roomId,
          unitIndex: i,
          enabled: enabled,
        ),
      );
    }
    setState(() {
      _vrfRoomStates[roomId] = List<bool>.filled(unitCount, enabled);
    });
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.subtitle,
  });

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}

class _OverviewBanner extends StatelessWidget {
  const _OverviewBanner({
    required this.systemType,
    required this.currentTemp,
    required this.voltage,
    required this.co2,
    required this.faultCount,
    required this.isSystemOn,
    required this.lastUpdated,
  });

  final HvacSystemType systemType;
  final double currentTemp;
  final double voltage;
  final double co2;
  final int faultCount;
  final bool isSystemOn;
  final DateTime lastUpdated;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final now = DateTime.now();
    final updatedLabel =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: LinearGradient(
          colors: isDark
              ? const [Color(0xFF0B7285), Color(0xFF0F172A)]
              : const [Color(0xFF0F766E), Color(0xFF134E4A)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1F0F766E),
            blurRadius: 30,
            offset: Offset(0, 16),
          ),
        ],
      ),
      padding: const EdgeInsets.all(24),
      child: Wrap(
        spacing: 18,
        runSpacing: 18,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.start,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 580),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0x1F0F172A) : const Color(0x14FFFFFF),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: isDark ? const Color(0x3322D3EE) : const Color(0x33FFFFFF),
                    ),
                  ),
                  child: const Text(
                    'Live telemetry',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.2,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  '${systemType.displayName} Overview',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                ),
                const SizedBox(height: 8),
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
            width: 250,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: isDark ? const Color(0x1F0F172A) : const Color(0x14FFFFFF),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: isDark ? const Color(0x3322D3EE) : const Color(0x33FFFFFF),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.event_note_rounded,
                      color: isDark ? const Color(0xFF5EEAD4) : Colors.white,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Updated $updatedLabel',
                      style: TextStyle(
                        color: isDark ? const Color(0xFFF8FAFC) : Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: isSystemOn ? const Color(0x3322C55E) : const Color(0x33EF4444),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    isSystemOn ? 'System ON' : 'System OFF',
                    style: TextStyle(
                      color: isDark ? const Color(0xFFF8FAFC) : Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  faultCount > 0 ? '$faultCount fault(s) active' : 'No active faults',
                  style: TextStyle(
                    color: isDark ? const Color(0xFFCBD5E1) : const Color(0xFFE2E8F0),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${currentTemp.toStringAsFixed(1)} C  |  ${voltage.toStringAsFixed(1)} V  |  ${co2.toStringAsFixed(0)} ppm',
                  style: TextStyle(
                    color: isDark ? const Color(0xFFCBD5E1) : const Color(0xFFE2E8F0),
                    height: 1.35,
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
              _KpiChip(
                icon: faultCount > 0 ? Icons.warning_rounded : Icons.check_circle_rounded,
                label: faultCount > 0 ? '$faultCount fault(s)' : 'No active faults',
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        color: isDark ? const Color(0x1F0F172A) : const Color(0x14FFFFFF),
        border: Border.all(color: isDark ? const Color(0x3322D3EE) : const Color(0x33FFFFFF)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: isDark ? const Color(0xFF5EEAD4) : Colors.white),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: isDark ? const Color(0xFFF8FAFC) : Colors.white,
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          color: isDark ? const Color(0xFF111827) : Colors.white,
        ),
        child: Stack(
          children: [
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              child: Container(width: 4, color: accent),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                color: isDark ? const Color(0xFFE2E8F0) : const Color(0xFF334155),
                              ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: accent.withAlpha(20),
                          borderRadius: BorderRadius.circular(14),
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
                          color: isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A),
                        ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF111827) : const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
                    ),
                    child: Text(
                      trendLabel,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: isDark ? const Color(0xFFCBD5E1) : const Color(0xFF475569),
                      ),
                    ),
                  ),
                ],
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
    required this.showAuxiliaryControls,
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
  final bool showAuxiliaryControls;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tone = isOn ? const Color(0xFF15803D) : const Color(0xFFB91C1C);
    final bg = isOn ? const Color(0xFFF0FDF4) : const Color(0xFFFEF2F2);
    final panelBg = isDark
        ? (isOn ? const Color(0xFF06281A) : const Color(0xFF2A1212))
        : bg;

    return Card(
      color: panelBg,
      child: Padding(
        padding: const EdgeInsets.all(18),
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
              const SizedBox(height: 8),
              Text(
                isOn ? 'Cooling cycle enabled' : 'System paused',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                    ),
              ),
              const SizedBox(height: 10),
              Container(
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF0F172A) : Colors.white.withAlpha(160),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
                  ),
                ),
                child: SwitchListTile.adaptive(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                  title: const Text(
                    'System Power',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                  ),
                  value: isOn,
                  onChanged: onSystemToggle,
                  activeColor: tone,
                ),
              ),
              if (showAuxiliaryControls) ...[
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
            ],
          ),
        ),
      ),
    );
  }
}

class VrfRoomControlPanel extends StatelessWidget {
  const VrfRoomControlPanel({
    super.key,
    required this.rooms,
    required this.roomStates,
    required this.roomFaults,
    required this.roomErrors,
    required this.onToggle,
    required this.onToggleAll,
  });

  final List<VrfRoom> rooms;
  final Map<String, List<bool>> roomStates;
  final Map<String, List<bool>> roomFaults;
  final Map<String, List<String>> roomErrors;
  final void Function({
    required String roomId,
    required int unitIndex,
    required bool enabled,
  }) onToggle;
  final void Function({
    required String roomId,
    required int unitCount,
    required bool enabled,
  }) onToggleAll;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF111827) : Colors.white;
    final borderColor = isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
    return Card(
      color: cardBg,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text('VRF Room Control', style: Theme.of(context).textTheme.titleMedium),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF111827) : const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: borderColor),
                  ),
                  child: Text(
                    'Apartment units',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: isDark ? const Color(0xFFCBD5E1) : const Color(0xFF475569),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Independent AC control for each room in the apartment.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 14),
            LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                final columns = width >= 900 ? 2 : 1;
                final childAspectRatio = width >= 900 ? 2.05 : 1.38;

                return GridView.count(
                  crossAxisCount: columns,
                  crossAxisSpacing: 14,
                  mainAxisSpacing: 14,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  childAspectRatio: childAspectRatio,
                  children: rooms.map((room) {
                    final states = roomStates[room.id] ?? List<bool>.filled(room.unitCount, false);
                    final faults = roomFaults[room.id] ?? List<bool>.filled(room.unitCount, false);
                    final errors = roomErrors[room.id] ?? List<String>.filled(room.unitCount, '');
                    return _VrfRoomCard(
                      room: room,
                      states: states,
                      faults: faults,
                      errors: errors,
                      onToggle: onToggle,
                      onToggleAll: onToggleAll,
                    );
                  }).toList(),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _VrfRoomCard extends StatelessWidget {
  const _VrfRoomCard({
    required this.room,
    required this.states,
    required this.faults,
    required this.errors,
    required this.onToggle,
    required this.onToggleAll,
  });

  final VrfRoom room;
  final List<bool> states;
  final List<bool> faults;
  final List<String> errors;
  final void Function({
    required String roomId,
    required int unitIndex,
    required bool enabled,
  }) onToggle;
  final void Function({
    required String roomId,
    required int unitCount,
    required bool enabled,
  }) onToggleAll;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final allOn = states.isNotEmpty && states.every((state) => state);
    final faultCount = faults.where((fault) => fault).length;
    final hasFault = faultCount > 0;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF111827) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: hasFault
              ? const Color(0xFFFCA5A5)
              : isDark
                  ? const Color(0xFF334155)
                  : const Color(0xFFE2E8F0),
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A0F172A),
            blurRadius: 18,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: SingleChildScrollView(
        physics: const ClampingScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    room.label,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                TextButton(
                  onPressed: () => onToggleAll(
                    roomId: room.id,
                    unitCount: room.unitCount,
                    enabled: !allOn,
                  ),
                  child: Text(allOn ? 'Turn All Off' : 'Turn All On'),
                ),
              ],
            ),
            if (faultCount > 0) ...[
              const SizedBox(height: 4),
              Row(
                children: [
                  const Icon(Icons.error_outline_rounded, color: Color(0xFFDC2626), size: 18),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '$faultCount unit(s) reporting fault',
                      style: const TextStyle(
                        color: Color(0xFFDC2626),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 10),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: room.unitCount,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                mainAxisExtent: 108,
              ),
              itemBuilder: (context, index) {
                final enabled = states[index];
                final faulted = faults[index];
                final errorText = errors[index];
                return _VrfUnitControlButton(
                  label: 'AC ${index + 1}',
                  enabled: enabled,
                  faulted: faulted,
                  errorText: errorText,
                  onTap: () {
                    onToggle(
                      roomId: room.id,
                      unitIndex: index + 1,
                      enabled: !enabled,
                    );
                  },
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _VrfUnitControlButton extends StatelessWidget {
  const _VrfUnitControlButton({
    required this.label,
    required this.enabled,
    required this.faulted,
    required this.errorText,
    required this.onTap,
  });

  final String label;
  final bool enabled;
  final bool faulted;
  final String errorText;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hasError = faulted || errorText.isNotEmpty;
    final accent = hasError
        ? const Color(0xFFDC2626)
        : enabled
            ? const Color(0xFF0E7490)
            : const Color(0xFF64748B);
    final background = hasError
        ? const Color(0xFFFFF1F2)
        : enabled
            ? const Color(0xFFE0F2FE)
            : const Color(0xFFF8FAFC);
    final statusText = hasError
        ? _friendlyVrfErrorLabel(errorText)
        : enabled
            ? 'ON'
            : 'OFF';
    final statusBg = hasError
        ? const Color(0xFFFEE2E2)
        : enabled
            ? const Color(0xFFCCFBF1)
            : const Color(0xFFE2E8F0);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(
            color: isDark
                ? (hasError ? const Color(0xFF2A1212) : enabled ? const Color(0xFF082F49) : const Color(0xFF111827))
                : background,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: hasError
                  ? const Color(0xFFFCA5A5)
                  : isDark
                      ? const Color(0xFF334155)
                      : const Color(0xFFE2E8F0),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      label,
                      style: TextStyle(
                        color: accent,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Icon(
                    enabled ? Icons.power_rounded : Icons.power_off_rounded,
                    size: 18,
                    color: accent,
                  ),
                ],
              ),
              const SizedBox(height: 2),
                Text(
                  hasError ? 'Requires attention' : enabled ? 'Running' : 'Stopped',
                  style: TextStyle(
                  color: isDark
                      ? const Color(0xFFCBD5E1)
                      : const Color(0xFF334155),
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.bottomLeft,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                  decoration: BoxDecoration(
                    color: statusBg,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    statusText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: accent,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _friendlyVrfErrorLabel(String code) {
  final normalized = code.trim().toLowerCase();
  if (normalized.isEmpty) {
    return 'Fault';
  }

  const known = <String, String>{
    'sensor_fault': 'Sensor Fault',
    'sensor_error': 'Sensor Error',
    'communication_lost': 'Communication Lost',
    'communication_error': 'Communication Error',
    'refrigerant_low': 'Refrigerant Low',
    'refrigerant_leak': 'Refrigerant Leak',
    'overcurrent': 'Overcurrent',
    'over_voltage': 'Over Voltage',
    'undervoltage': 'Under Voltage',
    'compressor_overheat': 'Compressor Overheat',
    'fan_fault': 'Fan Fault',
    'valve_fault': 'Valve Fault',
    'drainage_error': 'Drainage Error',
    'filter_clogged': 'Filter Clogged',
    'indoor_unit_fault': 'Indoor Unit Fault',
    'outdoor_unit_fault': 'Outdoor Unit Fault',
  };

  if (known.containsKey(normalized)) {
    return known[normalized]!;
  }

  return normalized.replaceAll('_', ' ');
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final safeHistory = history.isEmpty ? const [0.0] : history;
    final minTemp = safeHistory.reduce(math.min);
    final maxTemp = safeHistory.reduce(math.max);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Temperature History', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 3),
            Text(
              'Placeholder chart for the last 8 hours',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                _LegendChip(
                  color: const Color(0xFF0E7490),
                  label: 'Indoor temperature',
                ),
                const SizedBox(width: 10),
                Text(
                  'Range: ${minTemp.toStringAsFixed(1)} C - ${maxTemp.toStringAsFixed(1)} C',
                  style: TextStyle(
                    fontSize: 12,
                    color: isDark ? const Color(0xFFCBD5E1) : const Color(0xFF64748B),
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
                borderRadius: BorderRadius.circular(18),
                color: isDark ? const Color(0xFF111827) : const Color(0xFFF8FAFC),
                border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
              ),
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 24),
              child: CustomPaint(
                painter: TemperatureChartPainter(safeHistory),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '8h ago',
                  style: TextStyle(
                    fontSize: 12,
                    color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                  ),
                ),
                Text(
                  'Now',
                  style: TextStyle(
                    fontSize: 12,
                    color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                  ),
                ),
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF111827) : Colors.white,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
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
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: isDark ? const Color(0xFFCBD5E1) : const Color(0xFF334155),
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
          colors: [Color(0x6620B2AA), Color(0x0420B2AA)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(chartArea),
    );

    canvas.drawPath(
      smoothPath,
      Paint()
        ..color = const Color(0xFF0E7490)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    final pointFill = Paint()..color = const Color(0xFF0E7490);
    final halo = Paint()
      ..color = const Color(0x330E7490)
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
