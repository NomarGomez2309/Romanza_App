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
  void _select(int index) => setState(() => _selected = index);
  void _camera() => Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => const InstantCameraScreen()));

  Widget _today(String pairingStatus) => TodayScreen(
    importantDates: widget.importantDates,
    pairingStatus: pairingStatus,
    profileFocus: _profileFocus,
    onProfile: () => openSettings(
      context,
      widget.paletteController,
      returnFocus: _profileFocus,
      pairingRepository: widget.pairingRepository,
      pairingProfile: _pairingProfile,
    ),
    onCamera: _camera,
    onPlans: () => _select(1),
    onMemories: () => _select(2),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    extendBody: true,
    body: SafeArea(
      bottom: false,
      child: IndexedStack(
        index: _selected,
        children: [
          if (_pairingProfile == null)
            _today('Aún no hay una pareja vinculada')
          else
            ListenableBuilder(
              listenable: _pairingProfile!,
              builder: (context, _) =>
                  _today(switch (_pairingProfile!.profile) {
                    {'coupleId': String _} => 'Pareja vinculada',
                    null =>
                      _pairingProfile!.hasError
                          ? 'No pudimos consultar tu vínculo'
                          : 'Consultando vínculo…',
                    _ => 'Aún no hay una pareja vinculada',
                  }),
            ),
          const PlansScreen(),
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
