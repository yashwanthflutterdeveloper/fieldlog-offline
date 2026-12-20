import 'dart:async';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'journal.dart';
import 'api.dart';

const ink = Color(0xff123f38),
    mint = Color(0xffccf68a),
    paper = Color(0xfff5f6f0);
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    final dir = await getApplicationSupportDirectory();
    final log = Journal('${dir.path}/visits.db');
    final network = Connectivity();
    runApp(
      FieldLog(log, network.onConnectivityChanged, network.checkConnectivity),
    );
  } catch (_) {
    runApp(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: Text(
              'Cannot open visit storage. Check free space and restart.',
            ),
          ),
        ),
      ),
    );
  }
}

class FieldLog extends StatelessWidget {
  final Journal log;
  final Stream<List<ConnectivityResult>> changes;
  final Future<List<ConnectivityResult>> Function() check;
  final Future<void> Function(Visit) upload;
  const FieldLog(
    this.log,
    this.changes,
    this.check, {
    this.upload = postDemoVisit,
    super.key,
  });
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'Fieldlog',
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: ink, primary: ink),
      scaffoldBackgroundColor: paper,
      appBarTheme: const AppBarTheme(backgroundColor: paper),
      inputDecorationTheme: const InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(56),
          textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
        ),
      ),
    ),
    home: Today(this),
  );
}

class Today extends StatefulWidget {
  final FieldLog app;
  const Today(this.app, {super.key});
  @override
  State<Today> createState() => _TodayState();
}

class _TodayState extends State<Today> {
  late final SyncQueue queue;
  late final Timer timer;
  late final StreamSubscription<List<ConnectivityResult>> subscription;
  late final AppLifecycleListener lifecycle;
  bool online = false, failed = false;
  Journal get log => widget.app.log;
  @override
  void initState() {
    super.initState();
    queue = SyncQueue(log, (visit) async {
      if (!online || const bool.fromEnvironment('FAIL_SYNC')) {
        throw Exception('Unavailable');
      }
      await widget.app.upload(visit);
    });
    subscription = widget.app.changes.listen(
      update,
      onError: (_) => update([]),
    );
    lifecycle = AppLifecycleListener(onResume: refresh);
    timer = Timer.periodic(const Duration(seconds: 15), (_) => refresh());
    refresh();
  }

  Future<void> refresh() async {
    List<ConnectivityResult> result;
    try {
      result = await widget.app.check();
    } catch (_) {
      result = [];
    }
    update(result);
  }

  void update(List<ConnectivityResult> result) {
    if (!mounted) return;
    setState(
      () => online = result.any((item) => item != ConnectivityResult.none),
    );
    if (online) sync();
  }

  Future<void> sync() async {
    if (!online) return;
    try {
      final job = queue.flush();
      setState(() {});
      await job;
      if (mounted) setState(() => failed = log.pending.isNotEmpty);
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  @override
  void dispose() {
    timer.cancel();
    subscription.cancel();
    lifecycle.dispose();
    super.dispose();
  }

  Future<void> create() async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => VisitForm(log)),
    );
    if (saved == true && mounted) {
      setState(() {});
      sync();
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final visits = log.today(now);
    final count = log.pending.length;
    final status = !online
        ? 'Offline · Saved on device'
        : queue.busy
        ? 'Syncing…'
        : count == 0
        ? 'All synced'
        : failed
        ? 'Retrying soon'
        : 'Pending';
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  Row(
                    children: [
                      const Icon(Icons.storefront_rounded, color: ink),
                      const SizedBox(width: 8),
                      const Text(
                        'FIELDLOG',
                        style: TextStyle(
                          letterSpacing: 2,
                          fontWeight: FontWeight.w900,
                          color: ink,
                        ),
                      ),
                      const Spacer(),
                      Icon(
                        online
                            ? Icons.cloud_done_outlined
                            : Icons.cloud_off_outlined,
                        size: 18,
                      ),
                      Text(online ? '  Online' : '  Offline'),
                    ],
                  ),
                  const SizedBox(height: 26),
                  Text(
                    MaterialLocalizations.of(context).formatMediumDate(now),
                    style: const TextStyle(color: ink),
                  ),
                  const Text(
                    "Today’s visits",
                    style: TextStyle(
                      fontSize: 34,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1,
                      color: ink,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: ink,
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${visits.length} logged today',
                          style: const TextStyle(
                            color: mint,
                            fontWeight: FontWeight.bold,
                            fontSize: 23,
                          ),
                        ),
                        const Divider(color: Colors.white24, height: 28),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                '$status${count > 0 ? ' · $count pending' : ''}',
                                style: const TextStyle(color: Colors.white),
                              ),
                            ),
                            if (count > 0 && online && !queue.busy)
                              IconButton(
                                onPressed: sync,
                                tooltip: 'Retry now',
                                icon: const Icon(Icons.refresh, color: mint),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  if (visits.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 54),
                      child: Column(
                        children: [
                          Icon(
                            Icons.add_business_outlined,
                            size: 60,
                            color: ink,
                          ),
                          SizedBox(height: 14),
                          Text(
                            'No visits yet',
                            style: TextStyle(
                              fontSize: 21,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text('Log your first stop, even offline.'),
                        ],
                      ),
                    )
                  else
                    for (final v in visits) VisitTile(v),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: FilledButton.icon(
                onPressed: create,
                icon: const Icon(Icons.add),
                label: const Text('Log visit'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class VisitTile extends StatelessWidget {
  final Visit v;
  const VisitTile(this.v, {super.key});
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                v.shop,
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            Text(TimeOfDay.fromDateTime(v.time).format(context)),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 14,
          children: [
            Text(
              v.outcome,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            Text(
              v.synced ? '✓ Synced' : '◷ Pending',
              style: TextStyle(color: v.synced ? ink : const Color(0xff975000)),
            ),
          ],
        ),
        if (v.note.isNotEmpty)
          Padding(padding: const EdgeInsets.only(top: 10), child: Text(v.note)),
      ],
    ),
  );
}

class VisitForm extends StatefulWidget {
  final Journal log;
  const VisitForm(this.log, {super.key});
  @override
  State<VisitForm> createState() => _VisitFormState();
}

class _VisitFormState extends State<VisitForm> {
  final form = GlobalKey<FormState>();
  String shop = '', note = '', outcome = 'Visited';
  bool saved = false;
  void save() {
    if (saved || !form.currentState!.validate()) return;
    try {
      widget.log.add(shop.trim(), outcome, note.trim(), DateTime.now());
    } catch (_) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not save. Check storage and try again.'),
        ),
      );
      return;
    }
    saved = true;
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Log visit')),
    body: SafeArea(
      child: Form(
        key: form,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            TextFormField(
              decoration: const InputDecoration(labelText: 'Shop name'),
              textCapitalization: TextCapitalization.words,
              onChanged: (s) => shop = s,
              validator: (s) => s!.trim().isEmpty ? 'Enter a shop name' : null,
            ),
            const SizedBox(height: 24),
            const Text(
              'Outcome',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
            Wrap(
              spacing: 8,
              children: [
                for (final label in [
                  'Visited',
                  'Order placed',
                  'Follow up',
                  'Closed',
                ])
                  ChoiceChip(
                    label: Text(label),
                    selectedColor: mint,
                    selected: outcome == label,
                    onSelected: (_) => setState(() => outcome = label),
                  ),
              ],
            ),
            const SizedBox(height: 22),
            TextFormField(
              decoration: const InputDecoration(
                labelText: 'Note (optional)',
                alignLabelWithHint: true,
              ),
              minLines: 4,
              maxLines: 8,
              textCapitalization: TextCapitalization.sentences,
              onChanged: (s) => note = s,
            ),
            const SizedBox(height: 24),
            FilledButton(onPressed: save, child: const Text('Save visit')),
            const SizedBox(height: 12),
            const Text(
              'Saved on this phone first. Sync retries automatically.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    ),
  );
}
