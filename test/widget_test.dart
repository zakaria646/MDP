import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mdp_hvac/screens/system_selection_screen.dart';

void main() {
  testWidgets('shows the system selection screen', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: SystemSelectionScreen(),
      ),
    );

    expect(find.text('Select HVAC System'), findsOneWidget);
    expect(find.text('Split System'), findsOneWidget);
    expect(find.text('Chiller'), findsOneWidget);
    expect(find.text('VRF'), findsOneWidget);
  });
}
