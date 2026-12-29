const assert = require('node:assert/strict');
const { once } = require('node:events');
const http = require('node:http');
const { test } = require('node:test');
const { createPreviewAi } = require('./preview_ai.cjs');

test('Echo routes local and generated replies through the authenticated preview', async t => {
  const account = await fetch('http://127.0.0.1:19099/identitytoolkit.googleapis.com/v1/accounts:signUp?key=demo-resq-local-key', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ returnSecureToken: true }),
  });
  assert.equal(account.status, 200, 'Start the ResQ preview Auth emulator first');
  const { idToken } = await account.json();
  const calls = [];
  const localCalls = [];
  const handler = createPreviewAi({
    apiKey: 'fixture-key',
    model: 'openai-fixture',
    localModel: 'echo-local',
    localFetch: async (url, request) => {
      localCalls.push({ url, request });
      if (localCalls.length === 1) return new Response('', { status: 503 });
      return Response.json({ choices: [{ message: { content: 'Meet at Maple Hall.' } }] });
    },
    providerFetch: async (url, request) => {
      calls.push({ url, request });
      if (calls.length > 1) return new Response('private provider error', { status: 429 });
      return Response.json({ output: [
        { type: 'reasoning', summary: [] },
        { type: 'message', content: [{ type: 'output_text', text: 'Practice a fictional household check-in.' }] },
      ] });
    },
  });
  const server = http.createServer((req, res) => handler(req, res, req.url));
  server.listen(0, '127.0.0.1');
  await once(server, 'listening');
  t.after(() => new Promise(resolve => server.close(resolve)));
  const origin = `http://127.0.0.1:${server.address().port}`;
  const chat = (messages, useOpenAi, token = idToken) => fetch(`${origin}/api/ai/chat`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${token}` },
    body: JSON.stringify({ messages, useOpenAi }),
  });
  const question = [{ role: 'user', text: 'How should I pack a household kit?' }];

  assert.deepEqual(await (await fetch(`${origin}/api/ai/status`)).json(), {
    openAiConfigured: true,
    localModelConfigured: true,
  });
  assert.equal((await chat(question, true, 'invalid')).status, 401);
  assert.equal((await chat([{ role: 'model', text: 'Invalid history.' }], true)).status, 400);
  const local = await (await chat(question, false)).json();
  assert.equal(local.source, 'local');
  assert.match(local.text, /checklist/);
  const urgent = await (await chat([{ role: 'user', text: 'Someone is unconscious' }], true)).json();
  assert.equal(urgent.source, 'local');
  assert.match(urgent.text, /emergency services/);
  assert.equal(calls.length, 0);

  const history = [...question, { role: 'model', text: 'Start a checklist.' },
    { role: 'user', text: 'Can we practice this in a household drill?' }];
  const localAi = await (await chat(history, false)).json();
  assert.deepEqual(localAi, { source: 'local-ai', text: 'Meet at Maple Hall.' });
  assert.equal(localCalls[1].url, 'http://127.0.0.1:8086/v1/chat/completions');
  assert.deepEqual(JSON.parse(localCalls[1].request.body).messages.slice(1), history.map(turn => ({
    role: turn.role === 'model' ? 'assistant' : 'user', content: turn.text,
  })));
  const generated = await (await chat(history, true)).json();
  assert.deepEqual(generated, { source: 'openai', text: 'Practice a fictional household check-in.' });
  assert.equal(calls[0].url, 'https://api.openai.com/v1/responses');
  assert.equal(calls[0].request.headers.Authorization, 'Bearer fixture-key');
  const providerBody = JSON.parse(calls[0].request.body);
  assert.equal(providerBody.model, 'openai-fixture');
  assert.equal(providerBody.store, false);
  assert.deepEqual(providerBody.input, history.map(turn => ({
    role: turn.role === 'model' ? 'assistant' : 'user', content: turn.text,
  })));

  const limited = await chat(question, true);
  assert.equal(limited.status, 429);
  assert.doesNotMatch(await limited.text(), /private provider error|fixture-key/);
});
