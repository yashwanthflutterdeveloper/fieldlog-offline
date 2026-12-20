import 'dart:async';
import 'dart:io';
import 'package:fieldlog/journal.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'failed uploads survive restart and midnight, acknowledged visits stay sent',
    () async {
      final dir = Directory.systemTemp.createTempSync();
      final path = '${dir.path}/test.db';
      var log = Journal(path);
      final day = DateTime(2026, 1, 31, 23, 59);
      log.add("Jo's", 'Closed', 'Back Monday', day);
      log.add('Market', 'Visited', '', day);
      await SyncQueue(log, (v) async {
        if (v.id == 1) throw Exception();
      }).flush();
      log.db.close();
      log = Journal(path);
      expect(log.today(DateTime(2026, 2)), isEmpty);
      expect(log.pending.single.note, 'Back Monday');
      final sent = <int>[];
      final queue = SyncQueue(log, (v) async {
        sent.add(v.id);
      });
      await queue.flush();
      await queue.flush();
      expect(sent, [1]);
      expect(log.today(day).where((v) => v.synced), hasLength(2));
      log.db.close();
      dir.deleteSync(recursive: true);
    },
  );
  test(
    'overlapping triggers pick up new saves without double sending',
    () async {
      final log = Journal(':memory:');
      final gate = Completer<void>();
      final sent = <int>[];
      final queue = SyncQueue(log, (v) async {
        sent.add(v.id);
        await gate.future;
      });
      log.add('A', 'Closed', '', DateTime.now());
      final running = queue.flush();
      log.add('B', 'Visited', '', DateTime.now());
      await queue.flush();
      gate.complete();
      await running;
      expect(sent, [1, 2]);
      log.db.close();
    },
  );
}
