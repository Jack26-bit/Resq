const assert = require('node:assert/strict');
const { test } = require('node:test');
const { validateMessages, generateReply, emergencyPattern } = require('./echo.cjs');

test('Echo accepts short alternating turns and rejects injected roles and overlong turns', () => {
  const user = { role: 'user', text: ' Create a practice drill. ' };
  const model = { role: 'model', text: 'Start with a meeting point.' };
  assert.deepEqual(validateMessages([user, model, user]), [
    { role: 'user', content: 'Create a practice drill.' },
    { role: 'assistant', content: model.text },
    { role: 'user', content: 'Create a practice drill.' },
  ]);
  assert.equal(validateMessages([user, { ...model, role: 'system' }, user]), null);
  assert.equal(validateMessages([{ ...user, text: 'a'.repeat(1001) }]), null);
  assert.equal(validateMessages([user, model]), null);
  assert.equal(emergencyPattern.test('Someone can’t breathe'), true);
});

test('Echo keeps provider storage off and returns only completed output text', async () => {
  const input = [{ role: 'user', content: 'Help with a drill.' }];
  const providerFetch = async (url, options) => {
    assert.equal(url, 'https://api.openai.com/v1/responses');
    assert.equal(options.headers.Authorization, 'Bearer fixture');
    const payload = JSON.parse(options.body);
    assert.equal(payload.store, false);
    assert.deepEqual(payload.input, input);
    return {
      ok: true,
      json: async () => ({
        status: 'completed',
        output: [{ type: 'message', content: [{ type: 'output_text', text: 'Pick a meeting point.' }] }],
      }),
    };
  };
  assert.deepEqual(await generateReply(input, { key: 'fixture', model: 'fixture', providerFetch }), {
    text: 'Pick a meeting point.',
  });
  await assert.rejects(generateReply(input, {
    key: 'fixture', model: 'fixture',
    providerFetch: async () => ({ ok: true, json: async () => ({ status: 'incomplete' }) }),
  }));
});
