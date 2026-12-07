import 'package:cloud_firestore/cloud_firestore.dart';

import '../features/plans/plan.dart';

class SharedPlansRepository {
  SharedPlansRepository(FirebaseFirestore db, String coupleId, this.authorUid)
    : _db = db,
      _plans = db.collection('couples').doc(coupleId).collection('plans');

  final FirebaseFirestore _db;
  final CollectionReference<Map<String, dynamic>> _plans;
  final String authorUid;

  String newId() => _plans.doc().id;

  Stream<List<PlanDraft>> watch() => _plans
      .orderBy('start')
      .snapshots(includeMetadataChanges: true)
      .where(
        (event) =>
            !event.metadata.isFromCache && !event.metadata.hasPendingWrites,
      )
      .map(_decode);

  Future<List<PlanDraft>> readServer() async => _decode(
    await _plans
        .orderBy('start')
        .get(const GetOptions(source: Source.server))
        .timeout(const Duration(seconds: 15)),
  );

  Future<void> create(PlanDraft plan) async {
    final reference = _plans.doc(plan.id);
    final start = Timestamp.fromDate(plan.start);
    await _db.runTransaction<void>((transaction) async {
      final existing = (await transaction.get(reference)).data();
      final fields = {
        'authorUid': authorUid,
        'title': plan.title,
        'start': start,
        'minutes': plan.minutes,
        'kind': plan.kind.name,
      };
      if (existing == null) {
        transaction.set(reference, {
          ...fields,
          'createdAt': FieldValue.serverTimestamp(),
        });
      } else if (fields.entries.any(
        (entry) => existing[entry.key] != entry.value,
      )) {
        throw StateError('The plan ID is already in use.');
      }
    }, timeout: const Duration(seconds: 15));
  }

  static List<PlanDraft> _decode(QuerySnapshot<Map<String, dynamic>> snapshot) {
    return [for (final doc in snapshot.docs) ?_decodePlan(doc.id, doc.data())];
  }

  static PlanDraft? _decodePlan(String id, Map<String, dynamic> fields) {
    final title = fields['title'];
    final start = fields['start'];
    final minutes = fields['minutes'];
    final kind = PlanKind.values.asNameMap()[fields['kind']];
    if (title is! String ||
        start is! Timestamp ||
        minutes is! int ||
        kind == null) {
      return null;
    }
    return PlanDraft(
      id: id,
      title: title,
      start: start.toDate().toLocal(),
      minutes: minutes,
      kind: kind,
    );
  }
}
