# Fieldlog

A two-screen Flutter shop journal for Android and iOS. A visit is saved when SQLite commits the insert. The form stays open if the write fails.

## Run

Use Flutter 3.41.5 (Dart 3.11) with an Android device or emulator, or an iOS simulator on macOS. From the repository root run

    flutter run

The first build needs internet access to download dependencies. If several targets are available, choose the mobile device.

## Try it offline

1. Disable Wi-Fi and cellular data. Tap **Log visit**, enter a shop, select an outcome and optionally add a note.
2. Save. The visit appears under today's local date with **Pending** status.
3. Force-close and reopen the app on the same day. Check that the note and pending status survived.
4. Reconnect. Watch the visit change to **Synced**. The refresh button retries pending uploads manually.

To simulate a rejecting endpoint even while connected, run `flutter run --dart-define=FAIL_SYNC=true`. Save a visit and wait for the retry message. Run normally again without uninstalling to let the queue drain.

## How it works

- [Journal and SyncQueue](lib/journal.dart) use the visits table as the queue. Each new row starts unsynced. Success updates that row by ID. Failures and timeouts leave it eligible for another attempt. Overlapping triggers request another pass through the queue.
- [The app](lib/main.dart) checks connectivity on startup, resume, network changes and every 15 seconds while running. Saving also triggers sync. The list uses local midnight boundaries. The pending count includes older visits so crossing midnight never drops work.
- When connected, [the HTTP client](lib/api.dart) posts to [JSONPlaceholder](https://jsonplaceholder.typicode.com/posts). It sends a demo shop label based on the local row ID, a sample note, the selected outcome and a fixed demo user ID. Shop names, timestamps and notes stay local. **Synced** means the demo returned HTTP 201 with an integer ID. The API simulates creation and provides no remote backup. Uninstalling clears local storage. There is no background worker.

## Checks

Run `flutter test` and `flutter analyze`. Tests cover a failed upload across database close/reopen and midnight, concurrent saves during sync, form validation through offline save and reconnection, and HTTP retry after a 503 or missing ID.

## Next change

I would give each visit a client-generated UUID and have a real endpoint deduplicate by that ID. A crash after server acceptance but before the local acknowledgement could otherwise create a duplicate on retry.

Built with Codex. Photos and a screen recording are outside this submission.

