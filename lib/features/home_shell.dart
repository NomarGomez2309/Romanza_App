import 'package:flutter/material.dart';
import '../design_system/romanza_navigation.dart';
export '../design_system/romanza_navigation.dart';
import '../preferences/palette_controller.dart';
import 'settings/settings_sheet.dart';
import 'camera/camera_screen.dart';
import 'memories/memories_screen.dart';
import 'today/today_screen.dart';
import 'plans/plans_screen.dart';
import 'today/important_date.dart';
import '../services/couple_repository.dart';
import 'auth/session_scope.dart';
import 'pairing/pairing_profile.dart';
import 'plans/shared_plans_feed.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({
    super.key,
    required this.paletteController,
    this.importantDates = const [],
    this.pairingRepository,
  });
  final PaletteController paletteController;
  final List<ImportantDate> importantDates;
  final CoupleRepository? pairingRepository;
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  final _profileFocus = FocusNode(debugLabel: 'Inicio: cuenta');
  PairingProfile? _pairingProfile;
  AppLifecycleListener? _lifecycle;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final repository = widget.pairingRepository;
    if (_pairingProfile == null && repository != null) {
      final uid = SessionScope.maybeOf(context)?.identity?.uid;
      if (uid != null) {
        final profile = PairingProfile(
          snapshots: repository.watchProfile(uid),
          readServer: () => repository.readProfile(uid),
          refreshInterval: repository.profileRefreshInterval,
        );
        _pairingProfile = profile;
        _lifecycle = AppLifecycleListener(onResume: profile.refresh);
      }
    }
  }

  @override
  void dispose() {
    _lifecycle?.dispose();
    _pairingProfile?.dispose();
    _profileFocus.dispose();
    super.dispose();
  }

  int _selected = 0;
  DateTime? _planFocus;
  int _focusRequest = 0;
  void _select(int index) => setState(() => _selected = index);
  void _camera() => Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => const InstantCameraScreen()));

  Widget _today(String pairingStatus, PlanDraft? nextPlan) => TodayScreen(
    importantDates: widget.importantDates,
    pairingStatus: pairingStatus,
    nextSharedPlan: nextPlan,
    profileFocus: _profileFocus,
    onProfile: () => openSettings(
      context,
      widget.paletteController,
      returnFocus: _profileFocus,
      pairingRepository: widget.pairingRepository,
      pairingProfile: _pairingProfile,
    ),
    onCamera: _camera,
    onPlans: () {
      if (nextPlan == null) {
        _select(1);
      } else {
        setState(() {
          _planFocus = nextPlan.start;
          _focusRequest++;
          _selected = 1;
        });
      }
    },
    onMemories: () => _select(2),
  );

  static PlanDraft? _nextPlan(List<PlanDraft> plans) {
    final now = DateTime.now();
    PlanDraft? next;
    for (final plan in plans) {
      if (!plan.end.isAfter(now)) continue;
      if (next == null || plan.start.isBefore(next.start)) next = plan;
    }
    return next;
  }

  @override
  Widget build(BuildContext context) {
    final repository = widget.pairingRepository;
    final pairing = _pairingProfile;
    if (repository == null || pairing == null) {
      return _layout('Aún no hay una pareja vinculada', const PlansScreen());
    }
    return ListenableBuilder(
      listenable: pairing,
      builder: (context, _) {
        final profile = pairing.profile;
        if (profile case {
          'coupleId': final String coupleId,
          'uid': final String uid,
        }) {
          final plansRepository = repository.plansFor(coupleId, uid);
          return SharedPlansFeed(
            key: ValueKey((uid, coupleId)),
            repository: plansRepository,
            refreshInterval: repository.profileRefreshInterval,
            builder: (plans, status, retry, create) => _layout(
              'Pareja vinculada',
              PlansScreen(
                key: ValueKey((coupleId, _focusRequest)),
                sharedPlans: plans,
                sharedStatus: status,
                onRetry: retry,
                newSharedId: plansRepository.newId,
                createSharedPlan: create,
                focusDate: _planFocus,
              ),
              nextPlan: _nextPlan(plans),
            ),
          );
        }
        final link = profile == null
            ? pairing.hasError
                  ? 'No pudimos consultar tu vínculo'
                  : 'Consultando vínculo…'
            : 'Aún no hay una pareja vinculada';
        return _layout(
          link,
          PlansScreen(
            sharedPlans: const [],
            sharedStatus: profile == null
                ? link
                : 'Vincula tu cuenta en Mi Pareja para compartir planes.',
            onRetry: profile == null && pairing.hasError
                ? pairing.refresh
                : null,
          ),
        );
      },
    );
  }

  Widget _layout(String pairingStatus, Widget plans, {PlanDraft? nextPlan}) =>
      Scaffold(
        extendBody: true,
        body: SafeArea(
          bottom: false,
          child: IndexedStack(
            index: _selected,
            children: [
              _today(pairingStatus, nextPlan),
              plans,
              MemoriesScreen(onCamera: _camera),
            ],
          ),
        ),
        bottomNavigationBar: RomanzaNavigation(
          selected: _selected,
          onSelect: _select,
        ),
      );
}
