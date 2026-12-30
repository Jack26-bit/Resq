import { before, after, test } from 'node:test';
import { readFileSync } from 'node:fs';
import { initializeTestEnvironment, assertFails, assertSucceeds } from '@firebase/rules-unit-testing';
import { connectFirestoreEmulator, getFirestore, doc, setDoc, getDoc, getDocs, collection, query, where, updateDoc, deleteDoc, serverTimestamp, Timestamp } from 'firebase/firestore';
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
  const owner = pilotMember('profile-a').firestore();
  const other = pilotMember('profile-b').firestore();
  await assertSucceeds(setDoc(doc(owner, 'users/profile-a'), { name: 'Test profile' }));
  await assertSucceeds(getDoc(doc(owner, 'users/profile-a')));
  await assertFails(getDoc(doc(other, 'users/profile-a')));
  await assertFails(setDoc(doc(other, 'users/profile-a'), { name: 'Other account' }));
});

test('Storage limits access by owner and rejects unapproved file types', async () => {
  const bucket = 'gs://demo-resq-local.appspot.com';
  const owner = pilotMember('media-a').storage(bucket);
  const other = pilotMember('media-b').storage(bucket);
  const reportId = randomUUID();
  const path = 'sos_media/media-a/' + reportId + '/0';
  await assertSucceeds(setDoc(doc(pilotMember('media-a').firestore(), 'sos_reports/' + reportId), {
    ownerUid: 'media-a', description: 'Attachment fixture', location: null,
    criticality: 'Medical', timestamp: Timestamp.now(), status: 'PENDING_RESPONSE',
    expectedAttachments: 1,
  }));
  const bytes = new Uint8Array([1, 2, 3]);
  await assertFails(uploadBytes(ref(owner, path), bytes, { contentType: 'text/plain' }));
  await assertFails(uploadBytes(ref(other, path), bytes, { contentType: 'image/png' }));
  await assertFails(uploadBytes(ref(owner, path.replace(/0$/, '1')), bytes, { contentType: 'image/png' }));
  await assertFails(uploadBytes(ref(owner, 'sos_media/media-a/missing-report/0'), bytes, { contentType: 'image/png' }));
  await assertFails(uploadBytes(ref(owner, path), bytes, { contentType: 'image/svg+xml' }));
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
    const db = getFirestore(app);
    connectFirestoreEmulator(db, '127.0.0.1', firestorePort);
    await assertSucceeds(setDoc(doc(db, 'users/' + restored.user.uid), { name: 'Local preview' }));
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

test('only an authorized responder can create and acknowledge a durable receipt', async () => {
  const id = randomUUID();
  const reportPath = 'sos_reports/' + id;
  const path = 'sos_receipts/' + id;
  const owner = pilotMember('receipt-owner').firestore();
  const other = pilotMember('receipt-other').firestore();
  const signedOut = env.unauthenticatedContext().firestore();
  const responder = pilotMember('receipt-reviewer', {responder: true}).firestore();
  const seen = () => ({seenBy: 'receipt-reviewer', seenAt: serverTimestamp()});
  const ack = () => ({acknowledgedBy: 'receipt-reviewer', acknowledgedAt: serverTimestamp()});
  await assertFails(setDoc(doc(responder, path), seen()));
  await assertSucceeds(setDoc(doc(owner, reportPath), {
    ownerUid: 'receipt-owner', description: 'Fictional drill', location: null,
    criticality: 'Medical', timestamp: Timestamp.now(), status: 'PENDING_RESPONSE',
    expectedAttachments: 1,
  }));
  assert.equal((await assertSucceeds(getDoc(doc(owner, path)))).exists(), false);
  await assertFails(updateDoc(doc(owner, reportPath), { media_attachments: [] }));
  await assertFails(setDoc(doc(owner, reportPath + '-spoof'), {
    ...((await getDoc(doc(owner, reportPath))).data()),
    seenBy: 'forged',
  }));
  await assertFails(setDoc(doc(owner, path), seen()));
  await assertFails(setDoc(doc(other, path), seen()));
  await assertFails(setDoc(doc(signedOut, path), seen()));
  await assertFails(setDoc(doc(responder, path), ack()));
  await assertFails(setDoc(doc(responder, path), {...seen(), seenBy: 'somebody-else'}));
  await assertSucceeds(setDoc(doc(responder, path), seen()));
  await assertFails(setDoc(doc(responder, path), seen()));
  await assertFails(updateDoc(doc(owner, path), ack()));
  await assertSucceeds(updateDoc(doc(responder, path), ack()));
  await assertFails(updateDoc(doc(responder, path), ack()));
  const receipt = await assertSucceeds(getDoc(doc(owner, path)));
  assert.equal(receipt.data().acknowledgedBy, 'receipt-reviewer');
  await assertFails(getDoc(doc(other, path)));
  await assertFails(getDoc(doc(signedOut, path)));
});

test('account deletion request is private, owned and immutable from clients', async () => {
  const uid = 'delete-' + randomUUID();
  const owner = pilotMember(uid).firestore();
  const other = pilotMember('other-delete').firestore();
  const anon = env.unauthenticatedContext().firestore();
  const path = 'account_deletion_requests/' + uid;
  const request = () => ({requestedAt: serverTimestamp(), status: 'requested'});
  await assertFails(setDoc(doc(other, path), request()));
  await assertFails(setDoc(doc(anon, path), request()));
  await assertFails(setDoc(doc(owner, path), {...request(), status: 'completed'}));
  await assertSucceeds(setDoc(doc(owner, path), request()));
  await assertSucceeds(getDoc(doc(owner, path)));
  await assertFails(getDoc(doc(other, path)));
  await assertFails(updateDoc(doc(owner, path), {status: 'completed'}));
});

test('same immutable report ID retries once; account isolation remains enforced', async () => {
  const id = randomUUID();
  const uid = 'retry-fixture-' + id;
  const owner = pilotMember(uid).firestore();
  const other = pilotMember('other-' + id).firestore();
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

test('community requests have a shared feed and private, withdrawable offers', async () => {
  const id = randomUUID();
  const authorId = 'author-' + id;
  const helperId = 'helper-' + id;
  const strangerId = 'stranger-' + id;
  const author = pilotMember(authorId).firestore();
  const helper = pilotMember(helperId).firestore();
  const stranger = pilotMember(strangerId).firestore();
  const signedOut = env.unauthenticatedContext().firestore();
  const path = 'community_requests/' + id;
  const helpPath = path + '/offers/' + helperId;
  const write = {
    ownerUid: authorId, title: 'Sort drill supplies',
    details: 'Training exercise at the fictional West Hall.',
    status: 'open', createdAt: serverTimestamp(),
  };
  const offer = () => ({ createdAt: serverTimestamp() });

  await assertFails(setDoc(doc(helper, path), write));
  await assertFails(setDoc(doc(author, path), { ...write, phone: 'fictional field' }));
  await assertSucceeds(setDoc(doc(author, path), write));
  const feed = await assertSucceeds(getDocs(collection(helper, 'community_requests')));
  assert.ok(feed.docs.some(item => item.id === id));
  await assertFails(getDoc(doc(signedOut, path)));
  await assertFails(updateDoc(doc(helper, path), { status: 'closed' }));
  await assertFails(setDoc(doc(author, path + '/offers/' + authorId), offer()));
  await assertFails(setDoc(doc(stranger, helpPath), offer()));
  await assertSucceeds(setDoc(doc(helper, helpPath), offer()));
  assert.ok((await assertSucceeds(getDoc(doc(helper, helpPath)))).exists());
  await assertFails(getDoc(doc(stranger, helpPath)));
  await assertFails(getDocs(collection(helper, path, 'offers')));
  assert.equal((await assertSucceeds(getDocs(collection(author, path, 'offers')))).size, 1);
  await assertFails(deleteDoc(doc(stranger, helpPath)));
  await assertSucceeds(deleteDoc(doc(helper, helpPath)));
  assert.equal((await assertSucceeds(getDocs(collection(author, path, 'offers')))).size, 0);

  await assertSucceeds(setDoc(doc(helper, helpPath), offer()));
  await assertFails(updateDoc(doc(author, path), { status: 'closed', title: 'Changed' }));
  await assertSucceeds(updateDoc(doc(author, path), { status: 'closed' }));
  await assertFails(setDoc(doc(stranger, path + '/offers/' + strangerId), offer()));
  await assertSucceeds(deleteDoc(doc(helper, helpPath)));
  await assertFails(updateDoc(doc(author, path), { status: 'open' }));
});

test('neighborhood feeds separate updates, safety posts and volunteer membership', async () => {
  const run = randomUUID();
  const memberId = 'member-' + run;
  const neighborId = 'neighbor-' + run;
  const member = pilotMember(memberId).firestore();
  const neighbor = pilotMember(neighborId).firestore();
  const signedOut = env.unauthenticatedContext().firestore();
  const area = 'neighborhoods/demo-area-' + run;
  const path = area + '/community_requests';
  const membership = area + '/volunteers/' + memberId;
  const post = kind => ({ kind, ownerUid: memberId, status: 'open',
    title: 'Neighborhood practice update', details: 'A fictional neighborhood exercise.',
    createdAt: serverTimestamp() });
  for (const kind of ['update', 'highlight', 'safety', 'request']) {
    await assertSucceeds(setDoc(doc(member, path, kind), post(kind)));
  }
  await assertFails(setDoc(doc(member, path, 'bad'), post('official-alert')));
  assert.equal((await assertSucceeds(getDocs(collection(neighbor, path)))).size, 4);
  assert.equal((await assertSucceeds(getDocs(query(collection(neighbor, path), where('kind', '==', 'safety'))))).size, 1);
  assert.equal((await assertSucceeds(getDocs(collection(neighbor, area + '-other/community_requests')))).size, 0);
  await assertFails(getDocs(collection(signedOut, path)));
  await assertFails(setDoc(doc(neighbor, path, 'safety', 'offers', neighborId), { createdAt: serverTimestamp() }));
  await assertSucceeds(setDoc(doc(neighbor, path, 'request', 'offers', neighborId), { createdAt: serverTimestamp() }));
  await assertFails(setDoc(doc(neighbor, membership), { joinedAt: serverTimestamp() }));
  await assertSucceeds(setDoc(doc(member, membership), { joinedAt: serverTimestamp() }));
  await assertFails(getDoc(doc(neighbor, membership)));
  assert.ok((await assertSucceeds(getDoc(doc(member, membership)))).exists());
  await assertSucceeds(deleteDoc(doc(member, membership)));
});

test('an ordinary hosted account has no access before pilot admission', async () => {
  const outsider = env.authenticatedContext('outside', { aud: 'resq-hosted-fixture' });
  await assertFails(setDoc(doc(outsider.firestore(), 'users/outside'), { name: 'Outside user' }));
  await assertFails(getDocs(collection(outsider.firestore(), 'community_requests')));
  const storage = outsider.storage('gs://demo-resq-local.appspot.com');
  await assertFails(getBytes(ref(storage, 'sos_media/outside/fixture/0')));
});
