'use strict';

const assert = require('node:assert/strict');
const {after, before, test} = require('node:test');
const {readFileSync} = require('node:fs');
const {resolve} = require('node:path');
const {initializeTestEnvironment, assertSucceeds, assertFails} = require('@firebase/rules-unit-testing');
const {
  collection, doc, getDocFromServer, getDocsFromServer, orderBy, query,
  runTransaction, serverTimestamp, setDoc, updateDoc, deleteDoc, Timestamp,
} = require('firebase/firestore');

let env;
const couplePath = 'couples/pair';
const plansPath = `${couplePath}/plans`;

before(async () => {
  const port = process.env.FIRESTORE_EMULATOR_HOST?.match(/^(?:localhost|127\.0\.0\.1):(\d+)$/)?.[1];
  if (!port) throw Error('A loopback Firestore emulator is required.');
  env = await initializeTestEnvironment({
    projectId: 'demo-romanza-plan-rules',
    firestore: {
      host: '127.0.0.1',
      port: Number(port),
      rules: readFileSync(resolve(__dirname, '../../firestore.rules'), 'utf8'),
    },
  });
  await env.clearFirestore();
});

after(async () => { await env?.cleanup(); });

const client = (uid, verified = true) => env.authenticatedContext(uid, {email_verified: verified}).firestore();
const plan = authorUid => ({
  authorUid,
  title: 'Un café juntos',
  start: Timestamp.fromDate(new Date('2026-12-12T19:00:00Z')),
  minutes: 60,
  kind: 'date',
  createdAt: serverTimestamp(),
});

async function setCouple(status) {
  await env.withSecurityRulesDisabled(ctx =>
    setDoc(doc(ctx.firestore(), couplePath), {members: ['alba', 'leo'], status}));
}

test('shared plans require a verified active membership for create and server reads', async () => {
  await setCouple('active');
  const alba = client('alba');
  const leo = client('leo');
  const ref = doc(alba, plansPath, 'coffee');

  await assertSucceeds(runTransaction(alba, async tx => {
    assert.equal((await tx.get(ref)).exists(), false);
    tx.set(ref, plan('alba'));
  }));
  await assertSucceeds(setDoc(doc(leo, plansPath, 'dinner'), plan('leo')));
  const shared = await assertSucceeds(getDocsFromServer(query(collection(leo, plansPath), orderBy('start'))));
  assert.deepEqual(shared.docs.map(entry => entry.id), ['coffee', 'dinner']);
  assert.equal((await getDocFromServer(doc(client('alba'), plansPath, 'dinner'))).data().authorUid, 'leo');

  for (const [outsider, authorUid] of [
    [client('cris'), 'cris'],
    [client('alba', false), 'alba'],
    [env.unauthenticatedContext().firestore(), 'alba'],
  ]) {
    await assertFails(getDocFromServer(doc(outsider, ref.path)));
    await assertFails(getDocsFromServer(collection(outsider, plansPath)));
    await assertFails(setDoc(doc(outsider, plansPath, 'outside'), plan(authorUid)));
  }
  for (const patch of [{authorUid: 'leo'}, {title: '  '}, {minutes: 61}, {kind: 'other'}, {extra: true}]) {
    await assertFails(setDoc(doc(alba, plansPath, 'invalid'), {...plan('alba'), ...patch}));
  }
  await assertFails(updateDoc(ref, {title: 'Cambio'}));
  await assertFails(deleteDoc(ref));

  await setCouple('ended');
  for (const member of [alba, leo]) {
    await assertFails(getDocFromServer(doc(member, ref.path)));
    await assertFails(getDocsFromServer(collection(member, plansPath)));
  }
  await assertFails(setDoc(doc(alba, plansPath, 'after-unlink'), plan('alba')));
});
