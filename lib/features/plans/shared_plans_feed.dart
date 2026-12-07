import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../services/shared_plans_repository.dart';
import 'plan.dart';

class SharedPlansFeed extends StatefulWidget {
  const SharedPlansFeed({
    super.key,
    required this.repository,
    required this.builder,
    this.refreshInterval,
  });

  final SharedPlansRepository repository;
  final Duration? refreshInterval;
  final Widget Function(
    List<PlanDraft> plans,
    String? status,
    VoidCallback? retry,
    Future<void> Function(PlanDraft)? create,
  )
  builder;

  @override
  State<SharedPlansFeed> createState() => _SharedPlansFeedState();
}

class _SharedPlansFeedState extends State<SharedPlansFeed> {
  List<PlanDraft> _plans = const [];
  bool _loaded = false;
  bool _failed = false;
  bool _refreshing = false;
  int _revision = 0;
  late final StreamSubscription<List<PlanDraft>> _subscription;
  late final AppLifecycleListener _lifecycle;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _subscription = widget.repository.watch().listen(_receive, onError: _error);
    _lifecycle = AppLifecycleListener(onResume: _refresh);
    final interval = widget.refreshInterval;
    if (interval != null) _timer = Timer.periodic(interval, (_) => _refresh());
    unawaited(_refresh());
  }

  void _receive(List<PlanDraft> plans) {
    if (!mounted) return;
    _revision++;
    setState(() {
      _plans = plans;
      _loaded = true;
      _failed = false;
    });
  }

  void _error(Object _) {
    if (!mounted) return;
    _revision++;
    setState(() {
      _plans = const [];
      _loaded = false;
      _failed = true;
    });
  }

  Future<void> _refresh() async {
    if (_refreshing) return;
    _refreshing = true;
    final revision = _revision;
    try {
      final plans = await widget.repository.readServer();
      if (revision == _revision) _receive(plans);
    } catch (error) {
      if (revision == _revision) _error(error);
    } finally {
      _refreshing = false;
    }
  }

  Future<void> _create(PlanDraft plan) async {
    await widget.repository.create(plan);
    if (mounted && _loaded && !_plans.any((saved) => saved.id == plan.id)) {
      _receive([..._plans, plan]);
    }
    if (mounted) unawaited(_refresh());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _lifecycle.dispose();
    unawaited(_subscription.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(
    _plans,
    _loaded
        ? null
        : _failed
        ? 'No pudimos cargar los planes compartidos.'
        : 'Cargando sus planes…',
    _failed ? _refresh : null,
    _loaded ? _create : null,
  );
}
