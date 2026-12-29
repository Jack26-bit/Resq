const emergencyPattern =
  /\b(can(?:not|'t|’t) breathe|unconscious|bleeding heavily|trapped right now|fire right now|immediate danger)\b/i;
const emergency =
  'If someone is in immediate danger, contact local emergency services now. ResQ chat cannot dispatch help.';

const instructions = [
  'You are Echo, the ResQ pilot assistant for preparedness and community participation.',
  'Help with general preparedness, volunteer checklists, household plans, drills, and drafting constructive neighborhood updates.',
  'For possible emergencies, tell the user to contact local emergency services. Do not give medical, rescue, or hazardous instructions.',
  'Never invent live alerts, routes, services, numbers, and dispatch actions. Never request personal details. Decline harmful or unrelated requests.',
].join(' ');

function validateMessages(messages) {
  if (!Array.isArray(messages) || messages.length < 1 ||
      messages.length > 9 || messages.length % 2 === 0) return null;
  const input = [];
  for (const [index, message] of messages.entries()) {
    const user = index % 2 === 0;
    const text = typeof message?.text === 'string' ? message.text.trim() : '';
    if (message?.role !== (user ? 'user' : 'model') ||
        text.length < 1 || text.length > (user ? 1000 : 3000)) return null;
    input.push({ role: user ? 'user' : 'assistant', content: text });
  }
  return input;
}

async function generateReply(input, { key, model, providerFetch = fetch }) {
  const response = await providerFetch('https://api.openai.com/v1/responses', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${key}` },
    body: JSON.stringify({ model, instructions, input, store: false, max_output_tokens: 700 }),
    signal: AbortSignal.timeout(15_000),
  });
  if (response.status === 429) return { limited: true };
  if (!response.ok) throw new Error('Provider unavailable');
  const data = await response.json();
  if (data.status !== 'completed') throw new Error('Provider response incomplete');
  const text = data.output?.filter(item => item.type === 'message')
    .flatMap(item => item.content ?? [])
    .filter(part => part.type === 'output_text' && typeof part.text === 'string')
    .map(part => part.text).join('\n').trim();
  if (!text) throw new Error('No answer returned');
  return { text: text.slice(0, 3000) };
}

module.exports = { validateMessages, generateReply, emergencyPattern, emergency };
