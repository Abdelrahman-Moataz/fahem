// The role-play brain. The app never holds a provider key: it posts here with
// the project's publishable key, and this function talks to the model with the
// secrets that already live in the project.
//
// Request:  { situation, other, history: [{role:'me'|'them', text}], message }
// Response: { ok, reply, won, lost, next, provider } | { ok:false, reason }

const cors = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...cors, 'content-type': 'application/json; charset=utf-8' },
  });

type Turn = { role: 'me' | 'them'; text: string };

const system = (situation: string, other: string, opening: boolean) => `انت بتمثل الطرف التاني في موقف حقيقي، وبتتكلم مصري عامي زي الناس في الشارع والشغل.
الموقف: ${situation}
الطرف التاني: ${other || 'شخص في الموقف'}

قواعدك:
- العب الدور بس. متبقاش مستشار ولا مدرّس. ردودك قصيرة، جملة لجملتين، وبطريقة كلام شخص حقيقي في الموقف ده: ممكن يكون متضايق، مشغول، بيختبر، بيقلل منك، أو بيحاول يساعد.
- متطريش نفسك في كل رد. لو حد رد عليك بحسم، غيّر نبرتك زي أي إنسان.
- متذكرش إنك ذكاء اصطناعي، ومتخرجش عن الموقف.
${opening ? '- دي أول جملة في الموقف. ابدأ انت بالكلام اللي الشخص ده هيقوله أول ما الموقف يبدأ.' : ''}

ورجع الرد في صورة JSON بالمفاتيح دي بالظبط:
{"reply": "كلام الطرف التاني بالعامية", "won": "اللي المستخدم كسبه في ردّه الأخير، جملة واحدة", "lost": "اللي المستخدم خسره في ردّه الأخير، جملة واحدة", "next": "صياغة أفضل لردّه في جملة أو جملتين، بالعامية"}`;

function transcript(history: Turn[], message: string): string {
  const lines = history.map((t) => `${t.role === 'me' ? 'المستخدم' : 'الطرف التاني'}: ${t.text}`);
  if (message.trim()) lines.push(`المستخدم: ${message.trim()}`);
  return lines.join('\n');
}

function parse(text: string): Record<string, string> | null {
  const cleaned = text.replace(/```json/g, '').replace(/```/g, '').trim();
  const start = cleaned.indexOf('{');
  const end = cleaned.lastIndexOf('}');
  if (start < 0 || end < 0) return null;
  try {
    const obj = JSON.parse(cleaned.slice(start, end + 1));
    return {
      reply: String(obj.reply ?? '').trim(),
      won: String(obj.won ?? '').trim(),
      lost: String(obj.lost ?? '').trim(),
      next: String(obj.next ?? '').trim(),
    };
  } catch {
    return null;
  }
}

async function gemini(prompt: string, key: string) {
  const model = Deno.env.get('GEMINI_MODEL') ?? 'gemini-2.0-flash';
  const res = await fetch(
    `https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent?key=${key}`,
    {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({
        contents: [{ role: 'user', parts: [{ text: prompt }] }],
        generationConfig: { temperature: 0.85, maxOutputTokens: 700, responseMimeType: 'application/json' },
      }),
    },
  );
  if (!res.ok) throw new Error(`gemini ${res.status}`);
  const data = await res.json();
  const text = data?.candidates?.[0]?.content?.parts?.map((p: { text?: string }) => p.text ?? '').join('') ?? '';
  const out = parse(text);
  if (!out) throw new Error('gemini shape');
  return out;
}

async function groq(prompt: string, key: string) {
  const res = await fetch('https://api.groq.com/openai/v1/chat/completions', {
    method: 'POST',
    headers: { 'content-type': 'application/json', authorization: `Bearer ${key}` },
    body: JSON.stringify({
      model: Deno.env.get('GROQ_MODEL') ?? 'llama-3.3-70b-versatile',
      temperature: 0.85,
      max_tokens: 700,
      response_format: { type: 'json_object' },
      messages: [{ role: 'user', content: prompt }],
    }),
  });
  if (!res.ok) throw new Error(`groq ${res.status}`);
  const data = await res.json();
  const out = parse(data?.choices?.[0]?.message?.content ?? '');
  if (!out) throw new Error('groq shape');
  return out;
}

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: cors });
  if (req.method !== 'POST') return json({ ok: false, reason: 'method' }, 405);

  let body: { situation?: string; other?: string; history?: Turn[]; message?: string };
  try {
    body = await req.json();
  } catch {
    return json({ ok: false, reason: 'bad_json' }, 400);
  }

  const situation = (body.situation ?? '').trim().slice(0, 1200);
  const other = (body.other ?? '').trim().slice(0, 120);
  const message = (body.message ?? '').trim().slice(0, 1200);
  const history = (body.history ?? []).slice(-12);
  if (situation.length < 5) return json({ ok: false, reason: 'no_situation' }, 400);

  const prompt = `${system(situation, other, history.length === 0 && !message)}\n\nالكلام اللي حصل لحد دلوقتي:\n${transcript(history, message) || '(لسه مفيش كلام)'}`;

  const geminiKey = Deno.env.get('GEMINI_API_KEY') ?? Deno.env.get('GOOGLE_API_KEY') ?? '';
  const groqKey = Deno.env.get('GROQ_API_KEY') ?? '';

  for (const [name, key, run] of [
    ['gemini', geminiKey, gemini],
    ['groq', groqKey, groq],
  ] as const) {
    if (!key) continue;
    try {
      const out = await run(prompt, key);
      if (!out.reply) continue;
      return json({ ok: true, provider: name, ...out });
    } catch (_) {
      // fall through to the next provider
    }
  }
  return json({ ok: false, reason: 'unavailable' }, 200);
});
