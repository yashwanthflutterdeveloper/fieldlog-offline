import 'package:fieldlog/api.dart';
import 'package:fieldlog/journal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test(
    'retry until creation is acknowledged without exposing free text',
    () async {
      final log = Journal(':memory:');
      log.add('Private Shop', 'Closed', 'Private Note', DateTime.now());
      final replies = [
        http.Response('busy', 503),
        http.Response('{}', 201),
        http.Response('{"id":101}', 201),
      ];
      final client = MockClient((request) async {
        expect(request.method, 'POST');
        expect(
          request.url.toString(),
          'https://jsonplaceholder.typicode.com/posts',
        );
        expect(request.body, isNot(contains('Private')));
        expect(request.body, contains('Closed'));
        return replies.removeAt(0);
      });
      final queue = SyncQueue(log, (v) => sendVisit(client, v));
      await queue.flush();
      expect(log.pending, hasLength(1));
      await queue.flush();
      expect(log.pending, hasLength(1));
      await queue.flush();
      expect(log.pending, isEmpty);
      client.close();
      log.db.close();
    },
  );
}
