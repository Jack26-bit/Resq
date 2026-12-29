import { before, after, test } from 'node:test';
import { readFileSync } from 'node:fs';
import { initializeTestEnvironment, assertFails, assertSucceeds } from '@firebase/rules-unit-testing';
import { doc, setDoc, getDoc, updateDoc, Timestamp } from 'firebase/firestore';
let env;
before(async () => {
 env = await initializeTestEnvironment({projectId:'demo-resq-local',firestore:{host:'127.0.0.1',port:18080,rules:readFileSync(new URL('../../firestore.rules',import.meta.url),'utf8')},storage:{host:'127.0.0.1',port:19199,rules:readFileSync(new URL('../../storage.rules',import.meta.url),'utf8')}});
});
after(async()=>{if(env)await env.cleanup()});
test('owner, cross-account, signed out and responder transitions',async()=>{
 const owner=env.authenticatedContext('fixture-a').firestore();
 const other=env.authenticatedContext('fixture-b').firestore();
 const responder=env.authenticatedContext('fixture-r',{responder:true}).firestore();
 const anon=env.unauthenticatedContext().firestore();
 const path='sos_reports/fixture-001';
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
