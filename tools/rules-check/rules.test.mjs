import { before, after, test } from 'node:test';
import { readFileSync } from 'node:fs';
import { initializeTestEnvironment, assertFails, assertSucceeds } from '@firebase/rules-unit-testing';
import { doc, setDoc, getDoc, getDocs, collection, query, where, updateDoc, Timestamp } from 'firebase/firestore';
import { deleteApp, initializeApp } from 'firebase/app';
import { connectAuthEmulator, createUserWithEmailAndPassword, getAuth, signInWithEmailAndPassword, signOut } from 'firebase/auth';
import { deleteObject, getBytes, ref, uploadBytes } from 'firebase/storage';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
// Use separate emulators for automated tests so the mobile/web preview
// remains available and its running emulator session is not cleared.
const firestorePort = 28080;
const storagePort = 29199;
const authPort = 29099;
let env;
const pilotMember = (uid, claims = {}) => env.authenticatedContext(uid, { pilot: true, ...claims });
before(async () => {
 env = await initializeTestEnvironment({projectId:'demo-resq-local',firestore:{host:'127.0.0.1',port:firestorePort,rules:readFileSync(new URL('../../firestore.rules',import.meta.url),'utf8')},storage:{host:'127.0.0.1',port:storagePort,rules:readFileSync(new URL('../../storage.rules',import.meta.url),'utf8')}});
});

test('only the profile owner can access private profile data', async () => {
  const owner = env.authenticatedContext('profile-a').firestore();
  const other = env.authenticatedContext('profile-b').firestore();
  await assertSucceeds(setDoc(doc(owner, 'users/profile-a'), { name: 'Test profile' }));
  await assertSucceeds(getDoc(doc(owner, 'users/profile-a')));
  await assertFails(getDoc(doc(other, 'users/profile-a')));
  await assertFails(setDoc(doc(other, 'users/profile-a'), { name: 'Other account' }));
});

test('Storage limits access by owner and rejects unapproved file types', async () => {
  const bucket = 'gs://demo-resq-local.appspot.com';
  const owner = env.authenticatedContext('media-a').storage(bucket);
  const other = env.authenticatedContext('media-b').storage(bucket);
  const path = 'sos_media/media-a/local-fixture/attachment.png';
  const bytes = new Uint8Array([1, 2, 3]);
  await assertFails(uploadBytes(ref(owner, path), bytes, { contentType: 'text/plain' }));
  await assertFails(uploadBytes(ref(other, path), bytes, { contentType: 'image/png' }));
  await assertSucceeds(uploadBytes(ref(owner, path), bytes, { contentType: 'image/png' }));
  assert.deepEqual(new Uint8Array(await assertSucceeds(getBytes(ref(owner, path)))), bytes);
  await assertFails(getBytes(ref(other, path)));
  await assertFails(deleteObject(ref(owner, path)));
});

test('local email account can sign up, sign out and sign back in', async () => {
  const app = initializeApp({ projectId: 'demo-resq-local', apiKey: 'demo-resq-local-key' }, 'auth-test');
  try {
    const auth = getAuth(app);
    connectAuthEmulator(auth, `http://127.0.0.1:${authPort}`, { disableWarnings: true });
    const email = `${randomUUID()}@example.test`;
    const password = 'resq-test-password';
    const created = await createUserWithEmailAndPassword(auth, email, password);
    await signOut(auth);
    assert.equal(auth.currentUser, null);
    const restored = await signInWithEmailAndPassword(auth, email, password);
    assert.equal(restored.user.uid, created.user.uid);
    await signOut(auth);
  } finally {
    await deleteApp(app);
  }
});
after(async()=>{if(env)await env.cleanup()});
test('owner, cross-account, signed out and responder transitions',async()=>{
 const owner=pilotMember('fixture-a').firestore();
 const other=pilotMember('fixture-b').firestore();
 const responder=pilotMember('fixture-r',{responder:true}).firestore();
 const anon=env.unauthenticatedContext().firestore();
 const path='sos_reports/transition-' + randomUUID();
 const data={ownerUid:'fixture-a',description:'Synthetic test',criticality:'Medical',timestamp:Timestamp.now(),location:null,status:'PENDING_RESPONSE',ml_scan_data:null};
 await assertFails(setDoc(doc(other,path),data));
 await assertSucceeds(setDoc(doc(owner,path),data));
 await assertFails(getDoc(doc(other,path)));
 await assertFails(getDoc(doc(anon,path)));
 await assertSucceeds(getDoc(doc(responder,path)));
 await assertFails(updateDoc(doc(owner,path),{status:'RESOLVED'}));
 await assertFails(updateDoc(doc(responder,path),{status:'FABRICATED'}));
 await assertSucceeds(updateDoc(doc(responder,path),{status:'RESPONDING'}));
 await assertFails(setDoc(doc(owner,path),data));
});

test('same immutable report ID retries once; account isolation remains enforced', async () => {
  const id = randomUUID();
  const uid = 'retry-fixture-' + id;
  const owner = env.authenticatedContext(uid).firestore();
  const other = env.authenticatedContext('other-' + id).firestore();
  const record = {ownerUid: uid, description: 'Fictional restart retry', criticality: 'Medical',
    timestamp: Timestamp.now(), location: null, status: 'PENDING_RESPONSE', ml_scan_data: null};
  const path = 'sos_reports/' + id;
  await assertSucceeds(setDoc(doc(owner, path), record));
  // Same immutable document ID and payload after an interrupted acknowledgement.
  await assertSucceeds(setDoc(doc(owner, path), record));
  const ownerList = await assertSucceeds(getDocs(query(collection(owner, 'sos_reports'), where('ownerUid', '==', uid))));
  assert.equal(ownerList.size, 1);
  assert.equal(ownerList.docs[0].id, id);
  const otherList = await assertSucceeds(getDocs(query(collection(other, 'sos_reports'), where('ownerUid', '==', 'other-' + id))));
  assert.equal(otherList.size, 0);
  await assertFails(getDoc(doc(other, path)));
  await assertFails(updateDoc(doc(other, path), { description: 'Unauthorized edit' }));
  await assertFails(getDocs(query(collection(other, 'sos_reports'), where('ownerUid', '==', uid))));
});
