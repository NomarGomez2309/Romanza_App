'use strict';
const {initializeApp} = require('firebase-admin/app');
const {getFirestore} = require('firebase-admin/firestore');
const {onCall} = require('firebase-functions/v2/https');
const {createCore} = require('./core');
initializeApp();
const core = createCore(getFirestore());
// Only the isolated pairing emulator uses clients without App Check.
const pairingEmulator = process.env.FUNCTIONS_EMULATOR === 'true' &&
  process.env.GCLOUD_PROJECT === 'demo-romanza-pairing';
for (const [name, handler] of Object.entries(core)) {
  exports[name] = onCall({region: 'us-central1', enforceAppCheck: !pairingEmulator,
    maxInstances: 10, timeoutSeconds: 30}, handler);
}
