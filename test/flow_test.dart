import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:fieldlog/main.dart';
import 'package:fieldlog/journal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('save offline, then reconnect', (tester) async {
    final log = Journal(':memory:');
    final changes = StreamController<List<ConnectivityResult>>();
    await tester.pumpWidget(
      FieldLog(
        log,
        changes.stream,
        () async => [ConnectivityResult.none],
        upload: (_) async {},
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Log visit'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save visit'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a shop name'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, 'Corner Mart');
    await tester.tap(find.text('Closed'));
    await tester.enterText(find.byType(TextFormField).last, 'Return tomorrow');
    await tester.tap(find.text('Save visit'));
    await tester.pumpAndSettle();
    expect(find.text('Corner Mart'), findsOneWidget);
    expect(find.text('Closed'), findsOneWidget);
    expect(find.text('Return tomorrow'), findsOneWidget);
    expect(log.pending, hasLength(1));
    changes.add([ConnectivityResult.wifi]);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('All synced'), findsOneWidget);
    expect(log.pending, isEmpty);
    await tester.pumpWidget(const SizedBox());
    unawaited(changes.close());
    log.db.close();
  });
}
