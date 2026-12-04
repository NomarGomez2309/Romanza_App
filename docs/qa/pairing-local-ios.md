# Prueba local de Mi Pareja en iOS

Este recorrido usa Auth, Firestore y Functions del proyecto ficticio
`demo-romanza-pairing`. El arranque habitual de Romanza no activa el módulo.
Usa cuentas ficticias y los documentos de ejemplo de este entorno.

Desde la raíz del repositorio, con Node 22, Java 21 y Firebase CLI:

```sh
npm --prefix backend ci
firebase emulators:start --project demo-romanza-pairing \
  --config firebase.pairing-qa.json --only auth,firestore,functions
```

Publica los documentos de ejemplo en Firestore local:

```sh
curl --fail --request PATCH --header 'Authorization: Bearer owner' \
  --header 'Content-Type: application/json' \
  --data '{"fields":{"version":{"stringValue":"demo-pairing-v1"},"termsUrl":{"stringValue":"https://example.com/"},"privacyUrl":{"stringValue":"https://example.org/"},"testOnly":{"booleanValue":true}}}' \
  'http://127.0.0.1:8180/v1/projects/demo-romanza-pairing/databases/(default)/documents/legal/current'
```

Arranca el modo de prueba en un simulador de iPhone:

```sh
flutter run -d <ID_DEL_SIMULADOR> -t lib/auth_qa_main.dart \
  --dart-define=ROMANZA_PAIRING_QA=true
```

1. Registra y verifica dos cuentas ficticias. Los enlaces aparecen en el
   [emulador de correo](http://127.0.0.1:9190/emulator/v1/projects/demo-romanza-pairing/oobCodes).
2. Desde **Hoy**, toca los avatares y entra en **Administración de pareja**.
   En cada cuenta, revisa y confirma los documentos de ejemplo.
3. Con la primera cuenta, crea y copia el código. Cambiar de cuenta o volver a
   abrir la pantalla puede ocultar el código original. Conserva la copia para
   pasarla a la segunda cuenta. El código vence a los 15 minutos.
4. Desde la segunda cuenta, revisa el código y confirma la solicitud. Vuelve a
   la primera y confirma a la segunda. Ambas deben mostrar el vínculo en
   **Mi Pareja** y el estado **Pareja vinculada** en **Hoy**.
5. Desvincula desde una de las dos cuentas. Comprueba que el vínculo desaparece
   para ambas.

El módulo queda para pruebas locales. La habilitación en el proyecto real
requiere publicar las condiciones vigentes y preparar Firebase App Check.
