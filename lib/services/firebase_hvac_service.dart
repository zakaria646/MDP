import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';

import '../core/hvac_system_type.dart';

class HvacLiveData {
  const HvacLiveData({
    required this.temperature,
    required this.voltage,
    required this.co2,
    required this.status,
    required this.lastUpdated,
    required this.history,
  });

  final double temperature;
  final double voltage;
  final double co2;
  final String status;
  final DateTime lastUpdated;
  final List<double> history;

  HvacLiveData copyWith({
    double? temperature,
    double? voltage,
    double? co2,
    String? status,
    DateTime? lastUpdated,
    List<double>? history,
  }) {
    return HvacLiveData(
      temperature: temperature ?? this.temperature,
      voltage: voltage ?? this.voltage,
      co2: co2 ?? this.co2,
      status: status ?? this.status,
      lastUpdated: lastUpdated ?? this.lastUpdated,
      history: history ?? this.history,
    );
  }
}

class FirebaseHvacService {
  FirebaseHvacService(this.systemType);

  final HvacSystemType systemType;

  String get _basePath => 'hvac/${systemType.apiPath}';

  DatabaseReference get tempRef =>
      FirebaseDatabase.instance.ref('$_basePath/data/temperature');
  DatabaseReference get voltageRef =>
      FirebaseDatabase.instance.ref('$_basePath/data/voltage');
  DatabaseReference get co2Ref => FirebaseDatabase.instance.ref('$_basePath/data/co2');
  DatabaseReference get statusRef => FirebaseDatabase.instance.ref('$_basePath/data/status');

  DatabaseReference get acRef => FirebaseDatabase.instance.ref('$_basePath/commands/ac');
  DatabaseReference get fanRef => FirebaseDatabase.instance.ref('$_basePath/commands/fan');
  DatabaseReference get heaterRef =>
      FirebaseDatabase.instance.ref('$_basePath/commands/heater');

  DatabaseReference roomUnitRef(String roomId, int unitIndex) {
    return FirebaseDatabase.instance.ref('$_basePath/rooms/$roomId/ac_$unitIndex');
  }

  DatabaseReference roomUnitFaultRef(String roomId, int unitIndex) {
    return FirebaseDatabase.instance.ref('$_basePath/rooms/$roomId/ac_${unitIndex}_fault');
  }

  DatabaseReference roomUnitErrorRef(String roomId, int unitIndex) {
    return FirebaseDatabase.instance.ref('$_basePath/rooms/$roomId/ac_${unitIndex}_error');
  }

  Future<void> ensureAnonymousSignIn() async {
    if (FirebaseAuth.instance.currentUser == null) {
      await FirebaseAuth.instance.signInAnonymously();
    }
  }

  Stream<double> temperatureStream() {
    return tempRef.onValue.map(_doubleFromEvent);
  }

  Stream<double> voltageStream() {
    return voltageRef.onValue.map(_doubleFromEvent);
  }

  Stream<double> co2Stream() {
    return co2Ref.onValue.map(_doubleFromEvent);
  }

  Stream<bool> roomUnitFaultStream(String roomId, int unitIndex) {
    return roomUnitFaultRef(roomId, unitIndex).onValue.map(_boolFromEvent);
  }

  Stream<String> roomUnitErrorStream(String roomId, int unitIndex) {
    return roomUnitErrorRef(roomId, unitIndex).onValue
        .map((event) => event.snapshot.value?.toString().trim() ?? '');
  }

  Stream<String> statusStream() {
    return statusRef.onValue
        .map((event) => event.snapshot.value?.toString() ?? 'OFF');
  }

  Future<void> setSystemEnabled(bool enabled) async {
    await statusRef.set(enabled ? 'ON' : 'OFF');
  }

  Future<void> setCommand(DatabaseReference ref, bool enabled) async {
    await ref.set(enabled ? 1 : 0);
  }

  Future<void> setAc(bool enabled) => setCommand(acRef, enabled);
  Future<void> setFan(bool enabled) => setCommand(fanRef, enabled);
  Future<void> setHeater(bool enabled) => setCommand(heaterRef, enabled);

  Future<void> setRoomUnit({
    required String roomId,
    required int unitIndex,
    required bool enabled,
  }) async {
    await roomUnitRef(roomId, unitIndex).set(enabled ? 1 : 0);
  }

  double _doubleFromEvent(DatabaseEvent event) {
    final value = event.snapshot.value;
    if (value == null) {
      return 0;
    }
    return double.tryParse(value.toString()) ?? 0;
  }

  bool _boolFromEvent(DatabaseEvent event) {
    final value = event.snapshot.value;
    if (value == null) {
      return false;
    }
    final text = value.toString().trim().toLowerCase();
    if (text == '1' || text == 'true' || text == 'on' || text == 'fault') {
      return true;
    }
    return false;
  }

  HvacLiveData initialDataFor(HvacSystemType systemType) {
    switch (systemType) {
      case HvacSystemType.split:
        return HvacLiveData(
          temperature: 22.6,
          voltage: 230,
          co2: 580,
          status: 'OFF',
          lastUpdated: DateTime.fromMillisecondsSinceEpoch(0),
          history: [19.4, 19.8, 20.1, 20.9, 21.7, 22.2, 22.0, 22.6],
        );
      case HvacSystemType.chiller:
        return HvacLiveData(
          temperature: 7.4,
          voltage: 415,
          co2: 420,
          status: 'OFF',
          lastUpdated: DateTime.fromMillisecondsSinceEpoch(0),
          history: [8.3, 8.0, 7.9, 7.7, 7.6, 7.5, 7.4, 7.4],
        );
      case HvacSystemType.vrf:
        return HvacLiveData(
          temperature: 23.1,
          voltage: 240,
          co2: 610,
          status: 'OFF',
          lastUpdated: DateTime.fromMillisecondsSinceEpoch(0),
          history: [24.4, 24.0, 23.8, 23.6, 23.5, 23.4, 23.2, 23.1],
        );
    }
  }
}
