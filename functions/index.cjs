const { initializeApp } = require('firebase-admin/app');
const { getFirestore } = require('firebase-admin/firestore');
const { defineSecret, defineString } = require('firebase-functions/params');
const { onCall, HttpsError } = require('firebase-functions/v2/https');
const { validateMessages, generateReply, emergencyPattern, emergency } = require('./echo.cjs');

initializeApp();
const apiKey = defineSecret('OPENAI_API_KEY');
const model = defineString('OPENAI_MODEL', { default: 'gpt-5.4-mini' });

exports.echo = onCall({
  region: 'asia-south1',
  secrets: [apiKey],
  maxInstances: 2,
  concurrency: 4,
  timeoutSeconds: 30,
  cors: false,
}, async request => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Sign in to use Echo.');
  if (request.auth.token.pilot !== true) {
    throw new HttpsError('permission-denied', 'An invited pilot account is required.');
  }
  const input = validateMessages(request.data?.messages);
  if (!input) throw new HttpsError('invalid-argument', 'Send a short text conversation.');
  if (emergencyPattern.test(input.at(-1).content)) return { text: emergency, source: 'local' };

  const db = getFirestore();
  const quota = db.collection('_echo_quota').doc(request.auth.uid);
  const now = Date.now();
  const day = new Date(now).toISOString().slice(0, 10);
  await db.runTransaction(async transaction => {
    const last = (await transaction.get(quota)).data();
    const used = last?.day === day ? last.used : 0;
    if (used >= 20 || (last && now - last.lastRequest < 5000)) {
      throw new HttpsError('resource-exhausted', 'Echo limit reached. Use local guidance or try again later.');
    }
    transaction.set(quota, { day, used: used + 1, lastRequest: now });
  });

  let reply;
  try {
    reply = await generateReply(input, { key: apiKey.value(), model: model.value() });
  } catch {
    throw new HttpsError('unavailable', 'OpenAI is unavailable. Try again or use local guidance.');
  }
  if (reply.limited) {
    throw new HttpsError('resource-exhausted', 'OpenAI is busy. Try again or use local guidance.');
  }
  return { text: reply.text, source: 'openai' };
});
