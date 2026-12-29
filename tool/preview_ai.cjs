const authLookup = 'http://127.0.0.1:19099/identitytoolkit.googleapis.com/v1/accounts:lookup?key=demo-resq-local-key';
const maxBody = 40 * 1024;
const maxTurns = 9;
const localCompletion = 'http://127.0.0.1:8086/v1/chat/completions';
const emergency = 'If someone is in immediate danger, contact your local emergency services now. ResQ chat cannot dispatch help.';
const systemInstruction = [
  'You are Echo, the text assistant for ResQ, a neighborhood community and emergency-preparedness demo.',
  'Help with general preparedness, volunteer checklists, household plans, drills, and drafting constructive neighborhood updates. Be concise and practical.',
  'For a possible real emergency, tell the user to contact their local emergency services. Do not give diagnosis, treatment, rescue or hazardous instructions.',
  'Do not invent current alerts, routes, shelters, phone numbers, capabilities or dispatch actions. Never ask for personal information. Decline unrelated or harmful requests.',
].join(' ');

function localGuidance(text) {
  if (/\b(kit|supplies|pack|bag)\b/i.test(text)) {
    return 'Start a checklist for your household: water, shelf-stable food, a flashlight, batteries, a phone charger, and copies of essential contacts. Review quantities and any accessibility needs with your household.';
  }
  if (/\b(contact|contacts|communication|meet|meeting|reunite)\b/i.test(text)) {
    return 'For a household communication drill, choose a meeting point, agree on a backup point, and pick one person everyone can check in with. Practice how you would share a short status update.';
  }
  if (/\b(drill|evacuation|practice|exercise|plan)\b/i.test(text)) {
    return 'For a fictional drill, pick a scenario, agree on a meeting point, and walk through how everyone will check in. Include an accessibility check and write down one change to make before the next drill.';
  }
  return 'Local guidance covers three topics: putting together a kit, making a household communication plan, and running a practice drill. Choose one of those topics for a checklist.';
}

function json(response, status, body) {
  response.writeHead(status, {
    'Content-Type': 'application/json; charset=utf-8',
    'Cache-Control': 'no-store',
  });
  response.end(JSON.stringify(body));
}

async function readTurns(request) {
  const chunks = [];
  let size = 0;
  for await (const chunk of request.iterator({ destroyOnReturn: false })) {
    size += chunk.length;
    if (size > maxBody) throw new Error('Request too large');
    chunks.push(chunk);
  }
  const { messages, useOpenAi } = JSON.parse(Buffer.concat(chunks).toString('utf8'));
  if (!Array.isArray(messages) || messages.length < 1 || messages.length > maxTurns ||
      messages.length % 2 !== 1 || typeof useOpenAi !== 'boolean') {
    throw new Error('Invalid conversation');
  }
  const turns = messages.map((turn, index) => {
    const role = index % 2 === 0 ? 'user' : 'model';
    const text = typeof turn?.text === 'string' ? turn.text.trim() : '';
    if (turn?.role !== role || !text || text.length > (role === 'user' ? 1000 : 3000)) {
      throw new Error('Invalid message');
    }
    return { role, parts: [{ text }] };
  });
  return { turns, useOpenAi };
}

function createPreviewAi({
  apiKey = process.env.OPENAI_API_KEY?.trim(),
  model = process.env.OPENAI_MODEL?.trim() || 'gpt-5.4-mini',
  localModel = process.env.RESQ_LOCAL_AI_MODEL?.trim(),
  providerFetch = fetch,
  localFetch = fetch,
} = {}) {
  if (!/^[a-z][a-z0-9._-]+$/i.test(model)) throw new Error('Invalid OPENAI_MODEL');
  let recentRequests = [];
  let activeRequests = 0;
  let runningLocal = false;

  return async (request, response, pathname) => {
    const origin = request.headers.origin;
    if (!/^(localhost|127\.0\.0\.1)(:\d+)?$/.test(request.headers.host ?? '') ||
        (origin && origin !== `http://${request.headers.host}`)) {
      return json(response, 403, { error: 'AI preview is available only on this computer.' });
    }
    if (pathname === '/api/ai/status' && request.method === 'GET') {
      return json(response, 200, {
        openAiConfigured: Boolean(apiKey),
        localModelConfigured: Boolean(localModel),
      });
    }
    if (pathname !== '/api/ai/chat') return json(response, 404, { error: 'Route not found.' });
    if (request.method !== 'POST') return json(response, 405, { error: 'Use POST.' });
    if (request.headers['content-type']?.split(';')[0].trim() !== 'application/json') {
      return json(response, 415, { error: 'Use a JSON request.' });
    }

    const token = /^Bearer (\S{1,8192})$/.exec(request.headers.authorization ?? '')?.[1];
    if (!token) return json(response, 401, { error: 'Sign in to the local preview first.' });
    try {
      const account = await fetch(authLookup, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ idToken: token }),
        signal: AbortSignal.timeout(3000),
      });
      if (!account.ok || !(await account.json()).users?.[0]?.localId) {
        return json(response, 401, { error: 'Your local session expired. Sign in again.' });
      }
    } catch {
      return json(response, 503, { error: 'Local sign-in service is unavailable. Try again shortly.' });
    }

    let conversation;
    try {
      conversation = await readTurns(request);
    } catch {
      return json(response, 400, { error: 'Send a short text message with at most four previous exchanges.' });
    }
    const { turns, useOpenAi } = conversation;
    const text = turns.at(-1).parts[0].text;
    if (/\b(can(?:not|'t|’t) breathe|unconscious|bleeding heavily|trapped right now|fire right now|immediate danger)\b/i.test(text)) {
      return json(response, 200, { source: 'local', text: emergency });
    }
    if (!useOpenAi) {
      if (localModel && !runningLocal) {
        runningLocal = true;
        try {
          const result = await localFetch(localCompletion, {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify({
              model: localModel,
              messages: [{ role: 'system', content: systemInstruction }, ...turns.map(turn => ({
                role: turn.role === 'model' ? 'assistant' : 'user',
                content: turn.parts[0].text,
              }))],
              max_tokens: 240,
              temperature: 0.25,
              stream: false,
            }),
            signal: AbortSignal.timeout(35_000),
          });
          if (result.ok) {
            const content = (await result.json()).choices?.[0]?.message?.content;
            if (typeof content === 'string' && content.trim()) {
              return json(response, 200, { source: 'local-ai', text: content.trim().slice(0, 3000) });
            }
          }
        } catch {
          // A stopped or busy model still leaves the built-in guidance available.
        } finally {
          runningLocal = false;
        }
      }
      return json(response, 200, { source: 'local', text: localGuidance(text) });
    }
    if (!apiKey) return json(response, 503, { error: 'OpenAI is unavailable. Use local AI or guidance.' });

    const now = Date.now();
    recentRequests = recentRequests.filter(time => time > now - 60_000);
    if (activeRequests >= 2 || recentRequests.length >= 12) {
      return json(response, 429, { error: 'The local AI preview is busy. Try again shortly.' });
    }
    recentRequests.push(now);
    activeRequests++;
    try {
      const result = await providerFetch('https://api.openai.com/v1/responses', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${apiKey}` },
        body: JSON.stringify({
          model,
          instructions: systemInstruction,
          input: turns.map(turn => ({
            role: turn.role === 'model' ? 'assistant' : 'user',
            content: turn.parts[0].text,
          })),
          max_output_tokens: 700,
          store: false,
        }),
        signal: AbortSignal.timeout(15_000),
      });
      if (result.status === 429) {
        return json(response, 429, { error: 'OpenAI is rate-limited. Try again later or use local AI.' });
      }
      if (!result.ok) throw new Error('Provider request failed');
      const data = await result.json();
      const reply = data.output?.filter(item => item.type === 'message')
        .flatMap(item => item.content ?? [])
        .filter(part => part.type === 'output_text' && typeof part.text === 'string')
        .map(part => part.text).join('\n').trim();
      if (!reply) return json(response, 422, { error: 'OpenAI returned no reply. Try rephrasing your question.' });
      return json(response, 200, { source: 'openai', text: reply.slice(0, 3000) });
    } catch {
      return json(response, 502, { error: 'OpenAI could not respond. Retry or switch to local AI.' });
    } finally {
      activeRequests--;
    }
  };
}

module.exports = { createPreviewAi };
