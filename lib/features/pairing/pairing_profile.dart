import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

class PairingProfile extends ChangeNotifier {
  PairingProfile({
    required Stream<Map<String, dynamic>?> snapshots,
    required Future<Map<String, dynamic>?> Function() readServer,
    Duration? refreshInterval,
  }) : _readServer = readServer {
    _subscription = snapshots.listen((profile) {
      if (profile != null) _receive(profile);
    }, onError: (Object _) => _failed());
    if (refreshInterval != null) {
      _timer = Timer.periodic(refreshInterval, (_) {
        if (profile == null || profile?['coupleId'] != null) {
          unawaited(refresh());
        }
      });
    }
    unawaited(refresh());
  }

  final Future<Map<String, dynamic>?> Function() _readServer;
  late final StreamSubscription<Map<String, dynamic>?> _subscription;
  Timer? _timer;
  Future<void>? _refreshing;
  Map<String, dynamic>? _lastProfile;
  String? _endedCoupleId;
  bool _disposed = false;
  bool hasError = false;

  Map<String, dynamic>? get profile {
    final data = _lastProfile;
    if (data == null ||
        _endedCoupleId == null ||
        data['coupleId'] != _endedCoupleId) {
      return data;
    }
    return {...data, 'coupleId': null, 'partnerId': null};
  }

  void markUnlinked(String id) {
    if (_disposed) return;
    _endedCoupleId = id;
    notifyListeners();
    unawaited(refresh());
  }

  Future<void> refresh() => _refreshing ??= _refresh().whenComplete(() {
    _refreshing = null;
  });

  Future<void> _refresh() async {
    try {
      _receive(await _readServer());
    } catch (_) {
      _failed();
    }
  }

  void _receive(Map<String, dynamic>? data) {
    if (_disposed) return;
    final previous = _lastProfile?['updatedAt'];
    final next = data?['updatedAt'];
    if (previous is Timestamp && next is Timestamp) {
      final order = next.compareTo(previous);
      if (order < 0 || (order == 0 && !hasError)) return;
    }
    _lastProfile = data;
    hasError = false;
    notifyListeners();
  }

  void _failed() {
    if (_disposed) return;
    hasError = true;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    unawaited(_subscription.cancel());
    super.dispose();
  }
}
