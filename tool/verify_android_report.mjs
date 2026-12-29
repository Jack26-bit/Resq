// Local-only server-side assertion for the Android restart/reconnect walkthrough.
// Create both fresh fictional accounts through the app UI first.
// Usage: node tool/verify_android_report.mjs before|after phase1-...@example.test phase1-...@example.test PHASE1-...
import assert from 'node:assert/strict';

const [mode, ownerEmail, otherEmail, description] = process.argv.slice(2);
assert.ok(['before', 'after'].includes(mode), 'Use before or after.');
for (const email of [ownerEmail, otherEmail]) {
  assert.match(email ?? '', /^phase1-[a-z0-9-]+@example\.test$/);
}
assert.notEqual(ownerEmail, otherEmail);
assert.match(description ?? '', /^PHASE1-[A-Za-z0-9-]+$/);

// Fixed synthetic password for these fresh emulator-only accounts. No real
// account credentials or endpoints are accepted by this script.
const password = 'ResqFixture2026!';
const authUrl = 'http://127.0.0.1:19099/identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=demo-resq-local-key';
const docs = 'http://127.0.0.1:18080/v1/projects/demo-resq-local/databases/(default)/documents';
async function signIn(email) {
  const res = await fetch(authUrl, {method:'POST', headers:{'Content-Type':'application/json'},
    body:JSON.stringify({email, password, returnSecureToken:true})});
  assert.equal(res.status, 200, 'Sign in to the local emulator using the fictional app-created account.');
  const {localId, idToken} = await res.json();
  assert.ok(localId && idToken);
  return {uid:localId, token:idToken};
}
function headers(user) { return {Authorization:'Bearer '+user.token, 'Content-Type':'application/json'}; }
async function list(user, uid, expectedStatus = 200) {
  const res = await fetch(docs+':runQuery', {method:'POST', headers:headers(user),
    body:JSON.stringify({structuredQuery:{from:[{collectionId:'sos_reports'}],
      where:{fieldFilter:{field:{fieldPath:'ownerUid'},op:'EQUAL',value:{stringValue:uid}}}}})});
  assert.equal(res.status, expectedStatus);
  if (expectedStatus !== 200) return [];
  const rows = await res.json();
  return rows.filter(row => row.document).map(row => row.document);
}

const owner = await signIn(ownerEmail);
const other = await signIn(otherEmail);
assert.notEqual(owner.uid,other.uid);
const reports = await list(owner, owner.uid);
assert.equal(reports.length, mode === 'before' ? 0 : 1, 'Exactly the expected number of server records for the fresh account.');
assert.equal((await list(other, other.uid)).length, 0, 'Other account has no report.');
if (mode === 'after') {
  const record = reports[0];
  assert.equal(record.fields.description.stringValue, description, 'Server report matches the unique fictional UI fixture.');
  const id = record.name.split('/').at(-1);
  assert.match(id, /^[A-Za-z0-9-]+$/);
  const path = docs+'/sos_reports/'+id;
  const unauthorizedRead = await fetch(path,{headers:headers(other)});
  assert.equal(unauthorizedRead.status,403,'Other account cannot read owner report.');
  // Same value on purpose: exercise update authorization without changing the
  // fictional report even if a regression mistakenly allows the operation.
  const unauthorizedUpdate = await fetch(path+'?updateMask.fieldPaths=description',{
    method:'PATCH', headers:headers(other),
    body:JSON.stringify({fields:{description:{stringValue:description}}})});
  assert.equal(unauthorizedUpdate.status,403,'Other account cannot modify owner report.');
  await list(other,owner.uid,403);
  assert.equal((await list(owner,owner.uid)).length,1,'One report remains after denial checks.');
  console.log('PASS: one matching server report; second-account read, query and update denied. ID:',id);
} else {
  console.log('PASS: no report exists yet on the server for either fresh fictional account.');
}
