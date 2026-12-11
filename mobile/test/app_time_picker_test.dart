import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_flow/presentation/common_components/app_time_picker.dart';

void main() {
  testWidgets('time picker sheet returns the chosen time', (tester) async {
    tester.view.physicalSize = const Size(1080, 2200);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    TimeOfDay? res;
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (c) => TextButton(
          onPressed: () async => res = await showAppTimePicker(context: c, initialTime: const TimeOfDay(hour: 10, minute: 0)),
          child: const Text('go'),
        ),
      ),
    ));
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    expect(find.text('10'), findsWidgets);
    await tester.tap(find.text('confirm'));
    await tester.pumpAndSettle();
    expect(res, const TimeOfDay(hour: 10, minute: 0));
  });
}
