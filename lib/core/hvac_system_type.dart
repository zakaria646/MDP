import 'package:flutter/material.dart';

enum HvacSystemType { split, chiller, vrf }

extension HvacSystemTypeX on HvacSystemType {
  String get displayName {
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
