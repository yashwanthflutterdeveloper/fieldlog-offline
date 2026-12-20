import 'dart:convert';
import 'package:http/http.dart' as http;
import 'journal.dart';

Future<void> postDemoVisit(Visit visit) async {
  final client = http.Client();
  try {
    await sendVisit(client, visit).timeout(const Duration(seconds: 7));
  } finally {
    client.close();
  }
}

Future<void> sendVisit(http.Client client, Visit visit) async {
  // Keep free text out of the public API.
  final response = await client.post(
    Uri.https('jsonplaceholder.typicode.com', '/posts'),
    headers: {'Content-Type': 'application/json; charset=UTF-8'},
    body: jsonEncode({
      'userId': 1,
      'title': 'Demo shop ${visit.id}',
      'body': 'Sample visit',
      'outcome': visit.outcome,
    }),
  );
  if (response.statusCode != 201) {
    throw http.ClientException('HTTP ${response.statusCode}');
  }
  final data = jsonDecode(response.body);
  if (data is! Map || data['id'] is! int) {
    throw const FormatException('Missing acknowledgement');
  }
}
