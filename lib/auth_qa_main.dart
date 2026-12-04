import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'app.dart';
import 'features/auth/auth_repository.dart';
import 'services/couple_repository.dart';

const _pairingQa = bool.fromEnvironment('ROMANZA_PAIRING_QA');

void main() {
  if (!kDebugMode || kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) {
    throw UnsupportedError('La prueba local de acceso requiere iOS en debug.');
  }
  WidgetsFlutterBinding.ensureInitialized();
  late FirebaseAuthRepository repository;
  CoupleRepository? pairing;
  runApp(
    Directionality(
      textDirection: TextDirection.ltr,
      child: Banner(
        message: _pairingQa ? 'PAREJA · QA' : 'PRUEBA LOCAL',
        location: BannerLocation.topEnd,
        child: RomanzaApp(
          initialize: () async {
            final app = await _connect();
            final firestore = FirebaseFirestore.instanceFor(app: app);
            repository = FirebaseAuthRepository(
              auth: FirebaseAuth.instanceFor(app: app),
              database: firestore,
              enableGoogleSignIn: false,
            );
            if (_pairingQa) {
              final functions = FirebaseFunctions.instanceFor(app: app);
              functions.useFunctionsEmulator('localhost', 5101);
              pairing = CoupleRepository(
                functions: functions,
                db: firestore,
                profileRefreshInterval: const Duration(seconds: 5),
              );
            }
          },
          authRepositoryBuilder: () => repository,
          pairingRepositoryBuilder: () => pairing,
        ),
      ),
    ),
  );
}

Future<FirebaseApp> _connect() async {
  const name = _pairingQa ? 'pairing-qa' : 'auth-qa';
  final app = Firebase.apps.any((app) => app.name == name)
      ? Firebase.app(name)
      : await Firebase.initializeApp(
          name: name,
          options: const FirebaseOptions(
            apiKey: 'fake-api-key',
            appId: '1:1234567890:ios:abcdef1234567890',
            messagingSenderId: '1234567890',
            projectId: _pairingQa
                ? 'demo-romanza-pairing'
                : 'demo-romanza-auth',
          ),
        );
  final auth = FirebaseAuth.instanceFor(app: app);
  final firestore = FirebaseFirestore.instanceFor(app: app);
  await auth.useAuthEmulator('localhost', _pairingQa ? 9190 : 9099);
  firestore.useFirestoreEmulator('localhost', _pairingQa ? 8180 : 8080);
  return app;
}
