const { applicationDefault, initializeApp } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');

async function main() {
  const [projectId, uid, role] = process.argv.slice(2);
  if (!/^[a-z][a-z0-9-]{4,28}[a-z0-9]$/.test(projectId ?? '') ||
      projectId.startsWith('demo-') || !uid ||
      !['member', 'responder', 'remove'].includes(role) ||
      process.argv.length !== 5 || process.env.FIREBASE_AUTH_EMULATOR_HOST) {
    throw new Error('Usage: node functions/set-pilot-role.cjs PROJECT_ID UID member|responder|remove');
  }
  const auth = getAuth(initializeApp({ credential: applicationDefault(), projectId }));
  const user = await auth.getUser(uid);
  if (!user.email || user.disabled) {
    throw new Error('Set roles for active, individually provisioned email accounts.');
  }
  const claims = { ...user.customClaims };
  delete claims.pilot;
  delete claims.responder;
  if (role !== 'remove') claims.pilot = true;
  if (role === 'responder') claims.responder = true;
  await auth.setCustomUserClaims(uid, claims);
  if (role === 'remove' || (user.customClaims?.responder && role !== 'responder')) {
    await auth.revokeRefreshTokens(uid);
  }
  console.log(`Updated ${projectId}/${uid} to ${role}.`);
}

main().catch(error => {
  console.error(error.message);
  process.exitCode = 1;
});
