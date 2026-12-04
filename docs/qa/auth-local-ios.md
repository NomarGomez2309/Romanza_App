# Prueba local de acceso en iOS

Usa un simulador de iPhone, Firebase CLI y Java 21. Desde la raíz del repositorio,
arranca Auth y Firestore con las reglas del flujo habitual de Romanza:

```sh
firebase emulators:start --project demo-romanza-auth --config firebase.auth-qa.json --only auth,firestore
```

En otra terminal, abre la entrada de prueba en un simulador de iPhone:

```sh
flutter run -d <ID_DEL_SIMULADOR> -t lib/auth_qa_main.dart
```

La app muestra «PRUEBA LOCAL». Usa un correo ficticio y una contraseña exclusiva
para esta prueba. El entorno almacena sus perfiles en Firestore local y solo
admite el acceso con correo y contraseña. Usa el arranque habitual para probar
Google o un proveedor real de correo en un proyecto Firebase de pruebas.

1. Toca «Continuar con correo» y crea una cuenta de prueba.
2. Confirma que aparece «Revisa tu correo». Abre en el navegador el enlace de
   verificación que Auth imprime en la terminal de los emuladores.
3. Vuelve al iPhone, toca «Ya verifiqué mi correo» y completa el nombre.
4. Cierra por completo Romanza, vuelve a abrirla y confirma que regresa a Hoy
   con tu sesión. En Configuración, cierra sesión y vuelve a entrar con el
   mismo correo. Debe volver a Hoy sin pedir el nombre otra vez.

Puedes observar la cuenta y el perfil desde la interfaz de los emuladores en
`http://127.0.0.1:4000`. Mantén los emuladores activos durante la prueba. Al
detenerlos, los datos locales de esa ejecución se descartan.
