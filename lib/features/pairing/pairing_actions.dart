import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../services/couple_repository.dart';

class PairingActions extends StatefulWidget {
  const PairingActions({
    super.key,
    required this.repository,
    this.coupleId,
    this.partnerId,
    this.activeInviteId,
    this.onUnlinked,
  });
  final CoupleRepository repository;
  final String? coupleId, partnerId, activeInviteId;
  final void Function(String)? onUnlinked;

  @override
  State<PairingActions> createState() => _PairingActionsState();
}

class _PairingActionsState extends State<PairingActions> {
  final _token = TextEditingController();
  String? _createdToken;
  String? _createdInviteId;
  String? _message;
  bool _busy = false;
  Stream<Map<String, dynamic>?>? _invite, _couple;

  @override
  void initState() {
    super.initState();
    _updateStreams();
  }

  @override
  void didUpdateWidget(covariant PairingActions oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.activeInviteId != widget.activeInviteId ||
        oldWidget.coupleId != widget.coupleId ||
        oldWidget.repository != widget.repository) {
      _updateStreams();
    }
  }

  void _updateStreams() {
    final inviteId = widget.activeInviteId;
    final coupleId = widget.coupleId;
    _invite = inviteId == null ? null : widget.repository.watchInvite(inviteId);
    _couple = coupleId == null ? null : widget.repository.watchCouple(coupleId);
  }

  @override
  void dispose() {
    _token.dispose();
    super.dispose();
  }

  Future<bool> _confirm(String title, String body) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(body),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Confirmar'),
            ),
          ],
        ),
      ) ??
      false;
  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await action();
    } catch (e) {
      if (mounted) {
        _message = e is FirebaseFunctionsException
            ? e.message
            : 'No pudimos completar la acción. Inténtalo de nuevo.';
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _button(String label, Future<void> Function() action) => FilledButton(
    onPressed: _busy ? null : () => _run(action),
    child: Text(label),
  );
  @override
  Widget build(BuildContext context) {
    final coupleId = widget.coupleId;
    final inviteId = widget.activeInviteId;
    return Scaffold(
      appBar: AppBar(title: const Text('Mi Pareja')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            if (coupleId != null) ...[
              StreamBuilder<Map<String, dynamic>?>(
                key: ValueKey(coupleId),
                stream: _couple,
                builder: (context, snap) {
                  if (snap.hasError) {
                    return const Text(
                      'No pudimos cargar el vínculo. Revisa tu conexión.',
                    );
                  }
                  if (snap.data == null) {
                    return const Text('Consultando vínculo…');
                  }
                  final profiles = snap.data?['profiles'] as Map?;
                  final partner = profiles?[widget.partnerId] as Map?;
                  return Text(
                    partner?['displayName'] as String? ?? 'Pareja vinculada',
                  );
                },
              ),
              _button('Desvincularme', () async {
                if (await _confirm(
                  '¿Desvincular pareja?',
                  'Se cerrará el acceso compartido para ambos. Cerrar sesión no produce este cambio.',
                )) {
                  await widget.repository.unlink(coupleId);
                  if (!mounted) return;
                  widget.onUnlinked?.call(coupleId);
                  setState(() => _message = 'La pareja se desvinculó.');
                }
              }),
            ] else ...[
              const Text(
                'Invita a tu pareja. El código caduca en 15 minutos y ambos confirmaréis antes de vincular las cuentas.',
              ),
              _button('Crear invitación', () async {
                final invite = await widget.repository.createInvite();
                if (!mounted) return;
                setState(() {
                  _createdToken = invite['token'] as String;
                  _createdInviteId = invite['inviteId'] as String;
                });
              }),
              if (_createdToken != null && inviteId == _createdInviteId) ...[
                SelectableText(_createdToken!),
                _button('Copiar invitación', () async {
                  await Clipboard.setData(ClipboardData(text: _createdToken!));
                }),
              ],
              if (inviteId != null)
                StreamBuilder<Map<String, dynamic>?>(
                  key: ValueKey(inviteId),
                  stream: _invite,
                  builder: (context, snap) {
                    if (snap.hasError) {
                      return const Text('No pudimos cargar la invitación.');
                    }
                    final invite = snap.data;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(switch (invite?['status']) {
                          'open' => 'Esperando una solicitud',
                          'requested' => 'Solicitud recibida',
                          'revoked' => 'Invitación revocada',
                          _ => 'Consultando invitación…',
                        }),
                        if (invite?['status'] == 'requested')
                          _button(
                            'Confirmar a ${invite?['candidateName']}',
                            () async {
                              if (await _confirm(
                                'Confirmar pareja',
                                '¿Quieres vincular tu cuenta con ${invite?['candidateName']}?',
                              )) {
                                await widget.repository.confirm(inviteId);
                              }
                            },
                          ),
                        if (invite?['status'] == 'open' ||
                            invite?['status'] == 'requested')
                          _button(
                            'Revocar invitación',
                            () => widget.repository.revoke(inviteId),
                          ),
                      ],
                    );
                  },
                ),
              const SizedBox(height: 24),
              TextField(
                controller: _token,
                decoration: const InputDecoration(labelText: 'Código recibido'),
              ),
              _button('Revisar invitación', () async {
                final token = _token.text.trim();
                final preview = await widget.repository.preview(token);
                if (!mounted) return;
                if (await _confirm(
                  'Invitación de ${preview['ownerName']}',
                  'Enviarás una solicitud. La otra persona tendrá que confirmarla.',
                )) {
                  await widget.repository.request(token);
                  if (mounted) {
                    setState(
                      () => _message =
                          'Solicitud enviada. Esperando la confirmación de tu pareja.',
                    );
                  }
                }
              }),
            ],
            if (_busy) const LinearProgressIndicator(),
            if (_message != null) Text(_message!),
          ],
        ),
      ),
    );
  }
}
