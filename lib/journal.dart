import 'package:sqlite3/sqlite3.dart';

typedef Visit = ({
  int id,
  String shop,
  String outcome,
  String note,
  DateTime time,
  bool synced,
});

class Journal {
  final Database db;
  Journal(String path) : db = sqlite3.open(path) {
    db.execute(
      '''CREATE TABLE IF NOT EXISTS visits(
 id INTEGER PRIMARY KEY, shop TEXT NOT NULL, outcome TEXT NOT NULL,
 note TEXT NOT NULL, stamp INTEGER NOT NULL, synced INTEGER NOT NULL DEFAULT 0)''',
    );
  }
  void add(String shop, String outcome, String note, DateTime time) {
    db.execute('INSERT INTO visits(shop,outcome,note,stamp) VALUES(?,?,?,?)', [
      shop,
      outcome,
      note,
      time.millisecondsSinceEpoch,
    ]);
  }

  List<Visit> _read(String where, [List<Object?> args = const []]) => db
      .select(
        'SELECT * FROM visits WHERE $where ORDER BY stamp DESC,id DESC',
        args,
      )
      .map<Visit>(
        (r) => (
          id: r['id'],
          shop: r['shop'],
          outcome: r['outcome'],
          note: r['note'],
          time: DateTime.fromMillisecondsSinceEpoch(r['stamp']),
          synced: r['synced'] == 1,
        ),
      )
      .toList();
  List<Visit> today(DateTime now) => _read('stamp >= ? AND stamp < ?', [
    DateTime(now.year, now.month, now.day).millisecondsSinceEpoch,
    DateTime(now.year, now.month, now.day + 1).millisecondsSinceEpoch,
  ]);
  List<Visit> get pending => _read('synced=0');
  void acknowledge(int id) =>
      db.execute('UPDATE visits SET synced=1 WHERE id=?', [id]);
}

class SyncQueue {
  final Journal journal;
  final Future<void> Function(Visit) send;
  SyncQueue(this.journal, this.send);
  bool busy = false;
  bool _again = false;
  Future<void> flush() async {
    if (busy) {
      _again = true;
      return;
    }
    busy = true;
    try {
      do {
        _again = false;
        for (final visit in journal.pending.reversed) {
          try {
            await send(visit).timeout(const Duration(seconds: 8));
          } on Exception {
            continue;
          }
          journal.acknowledge(visit.id);
        }
      } while (_again);
    } finally {
      busy = false;
    }
  }
}
