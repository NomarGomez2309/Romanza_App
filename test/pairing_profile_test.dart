import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:romanza/features/pairing/pairing_profile.dart';

Map<String, dynamic> data(String? coupleId, int revision) => {
  'coupleId': coupleId,
  'partnerId': coupleId == null ? null : 'partner',
  'updatedAt': Timestamp.fromMillisecondsSinceEpoch(revision),
};

void main() {
  test(
    'confirmed unlink clears the old name despite a late snapshot',
    () async {
      final snapshots = StreamController<Map<String, dynamic>?>.broadcast(
        sync: true,
      );
      final profile = PairingProfile(
        snapshots: snapshots.stream,
        readServer: () async => data('old-couple', 1),
      );
      await profile.refresh();
      expect(profile.profile?['coupleId'], 'old-couple');

      profile.markUnlinked('old-couple');
      snapshots.add(data('old-couple', 1));
      expect(profile.profile?['coupleId'], isNull);
      expect(profile.profile?['partnerId'], isNull);

      snapshots.add(data('new-couple', 3));
      await profile.refresh();
      expect(profile.profile?['coupleId'], 'new-couple');
      profile.dispose();
      await snapshots.close();
    },
  );

  testWidgets('the other account refreshes even without a live update', (
    tester,
  ) async {
    var server = data('old-couple', 1);
    final snapshots = StreamController<Map<String, dynamic>?>.broadcast();
    final profile = PairingProfile(
      snapshots: snapshots.stream,
      readServer: () async => server,
      refreshInterval: const Duration(seconds: 5),
    );
    await tester.pump();
    expect(profile.profile?['coupleId'], 'old-couple');

    server = data(null, 2);
    await tester.pump(const Duration(seconds: 5));
    expect(profile.profile?['coupleId'], isNull);
    expect(profile.profile?['partnerId'], isNull);
    profile.dispose();
    unawaited(snapshots.close());
  });
}
