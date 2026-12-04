import 'dart:async';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../services/couple_repository.dart';
import 'pairing_actions.dart';
import 'pairing_profile.dart';

class PairingSetupScreen extends StatefulWidget {
  const PairingSetupScreen({
    super.key,
    required this.repository,
    required this.pairingProfile,
  });

  final CoupleRepository repository;
  final PairingProfile pairingProfile;

  @override
  State<PairingSetupScreen> createState() => _PairingSetupScreenState();
}

class _PairingSetupScreenState extends State<PairingSetupScreen> {
  late var _policy = widget.repository.watchPolicy();

  @override
  void initState() {
    super.initState();
    unawaited(widget.pairingProfile.refresh());
  }

  void _retry() {
    setState(() => _policy = widget.repository.watchPolicy());
    unawaited(widget.pairingProfile.refresh());
  }

  Widget _status(String message, {bool canRetry = false}) => Scaffold(
    appBar: AppBar(title: const Text('Mi Pareja')),
    body: SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(message, textAlign: TextAlign.center),
              if (canRetry) ...[
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _retry,
                  child: const Text('Reintentar'),
                ),
              ],
            ],
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.pairingProfile,
    builder: (context, _) => StreamBuilder(
      key: ObjectKey(_policy),
      stream: _policy,
      builder: (context, policySnapshot) {
        final profile = widget.pairingProfile.profile;
        if ((profile == null && widget.pairingProfile.hasError) ||
            policySnapshot.hasError) {
          return _status(
            'No pudimos cargar Mi Pareja. Revisa tu conexión.',
            canRetry: true,
          );
        }
        final policy = policySnapshot.data;
        if (profile == null ||
            policySnapshot.connectionState == ConnectionState.waiting) {
          return _status('Cargando Mi Pareja…');
        }
        final version = policy?['version'];
        final terms = _legalUri(policy?['termsUrl']);
        final privacy = _legalUri(policy?['privacyUrl']);
        if (version is! String ||
            version.isEmpty ||
            terms == null ||
            privacy == null) {
          return _status(
            'Las condiciones todavía no están disponibles.',
            canRetry: true,
          );
        }
        if (profile['acceptedTermsVersion'] != version) {
          return _PairingConsent(
            key: ValueKey(version),
            terms: terms,
            privacy: privacy,
            testOnly: policy?['testOnly'] == true,
            accept: () => widget.repository.acceptTerms(version),
          );
        }
        return PairingActions(
          repository: widget.repository,
          coupleId: profile['coupleId'] as String?,
          partnerId: profile['partnerId'] as String?,
          activeInviteId: profile['activeInviteId'] as String?,
          onUnlinked: widget.pairingProfile.markUnlinked,
        );
      },
    ),
  );

  Uri? _legalUri(Object? value) {
    final uri = value is String ? Uri.tryParse(value) : null;
    return uri?.scheme == 'https' && uri!.host.isNotEmpty ? uri : null;
  }
}

class _PairingConsent extends StatefulWidget {
  const _PairingConsent({
    super.key,
    required this.terms,
    required this.privacy,
    required this.testOnly,
    required this.accept,
  });
  final Uri terms, privacy;
  final bool testOnly;
  final Future<void> Function() accept;

  @override
  State<_PairingConsent> createState() => _PairingConsentState();
}

class _PairingConsentState extends State<_PairingConsent> {
  bool _checked = false;
  bool _busy = false;
  String? _error;

  Future<void> _accept() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.accept();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error is FirebaseFunctionsException
            ? error.message ?? 'No pudimos guardar tu aceptación.'
            : 'No pudimos guardar tu aceptación.';
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _open(Uri url) async {
    try {
      if (await launchUrl(url, mode: LaunchMode.externalApplication)) return;
    } catch (_) {
      // Show the same action feedback on each supported platform.
    }
    if (mounted) setState(() => _error = 'No pudimos abrir el documento.');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Mi Pareja')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text(
            widget.testOnly
                ? 'Estos documentos pertenecen al entorno de prueba.'
                : 'Revisa las condiciones para vincular tu cuenta.',
          ),
          TextButton(
            onPressed: () => _open(widget.terms),
            child: const Text('Condiciones de uso'),
          ),
          TextButton(
            onPressed: () => _open(widget.privacy),
            child: const Text('Política de privacidad'),
          ),
          CheckboxListTile(
            title: const Text('He leído y acepto los documentos'),
            value: _checked,
            onChanged: _busy
                ? null
                : (value) => setState(() => _checked = value ?? false),
          ),
          FilledButton(
            onPressed: _checked && !_busy ? _accept : null,
            child: const Text('Aceptar y continuar'),
          ),
          if (_error != null) Text(_error!),
        ],
      ),
    ),
  );
}
