import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';

import 'shared_plans_repository.dart';

class CoupleRepository {
  CoupleRepository({
    FirebaseFunctions? functions,
    FirebaseFirestore? db,
    this.profileRefreshInterval,
  }) : _functions = functions ?? FirebaseFunctions.instance,
       _db = db ?? FirebaseFirestore.instance;
  final FirebaseFunctions _functions;
  final FirebaseFirestore _db;
  final Duration? profileRefreshInterval;
  SharedPlansRepository plansFor(String coupleId, String uid) =>
      SharedPlansRepository(_db, coupleId, uid);
  Future<Map<String, dynamic>> _call(
    String name, [
    Map<String, dynamic>? data,
  ]) async {
    final result = await _functions
        .httpsCallable(
          name,
          options: HttpsCallableOptions(timeout: const Duration(seconds: 30)),
        )
        .call(data ?? {});
    return Map<String, dynamic>.from(result.data as Map);
  }

  Future<Map<String, dynamic>> createInvite() => _call('createInvite');
  Future<void> acceptTerms(String version) async {
    await _call('acceptTerms', {'version': version, 'accepted': true});
  }

  Stream<Map<String, dynamic>?> watchProfile(String uid) =>
      _watch('users/$uid');
  Future<Map<String, dynamic>?> readProfile(String uid) async =>
      (await _db.doc('users/$uid').get(const GetOptions(source: Source.server)))
          .data();
  Stream<Map<String, dynamic>?> watchPolicy() async* {
    final document = _db.doc('legal/current');
    final current = await document
        .get(const GetOptions(source: Source.server))
        .timeout(const Duration(seconds: 15));
    yield current.data();
    yield* document
        .snapshots(includeMetadataChanges: true)
        .where((snapshot) => !snapshot.metadata.isFromCache)
        .map((snapshot) => snapshot.data());
  }

  Future<Map<String, dynamic>> preview(String token) =>
      _call('previewInvite', {'token': token.trim()});
  Future<void> request(String token) async {
    await _call('requestInvite', {'token': token.trim()});
  }

  Future<void> confirm(String inviteId) async {
    await _call('confirmInvite', {'inviteId': inviteId});
  }

  Future<void> revoke(String inviteId) async {
    await _call('revokeInvite', {'inviteId': inviteId});
  }

  Future<void> unlink(String coupleId) async {
    await _call('unlinkCouple', {'confirmed': true, 'coupleId': coupleId});
  }

  Stream<Map<String, dynamic>?> watchInvite(String id) => _watch('invites/$id');
  Stream<Map<String, dynamic>?> watchCouple(String id) => _watch('couples/$id');

  Stream<Map<String, dynamic>?> _watch(String path) => _db
      .doc(path)
      .snapshots(includeMetadataChanges: true)
      .map(
        (snapshot) => snapshot.metadata.isFromCache ? null : snapshot.data(),
      );
}
