import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patrol/patrol.dart';

void main() {
  patrolTest('owned Android harness survives a native home transition', (
    $,
  ) async {
    await $.pumpWidgetAndSettle(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: Text(
              'Bookwell native test harness',
              key: Key('harness-ready'),
            ),
          ),
        ),
      ),
    );
    expect(find.byKey(const Key('harness-ready')), findsOneWidget);
    await $.platform.mobile.pressHome();
  });
}
