import { createRemoteJWKSet, jwtVerify } from 'jose';

const firebaseKeys = createRemoteJWKSet(new URL(
  'https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com',
));
const groqEndpoint = 'https://api.groq.com/openai/v1/chat/completions';

export default {
  async fetch(request, env) {
    const headers = {
      'Access-Control-Allow-Origin': env.WEB_ORIGIN,
      'Cache-Control': 'no-store',
      Vary: 'Origin',
    };
    const send = (body, status = 200) => Response.json(body, { status, headers });

    const path = new URL(request.url).pathname;
    if (path !== '/chat' && path !== '/receipt') return send({ error: 'not_found' }, 404);
    if (request.headers.get('Origin') !== env.WEB_ORIGIN) {
      return send({ error: 'invalid_origin' }, 403);
    }
    if (request.method === 'OPTIONS') {
      return new Response(null, {
        status: 204,
        headers: {
          ...headers,
          'Access-Control-Allow-Methods': 'POST',
          'Access-Control-Allow-Headers': 'Authorization, Content-Type',
          'Access-Control-Max-Age': '600',
        },
      });
    }
    if (request.method !== 'POST') return send({ error: 'invalid_method' }, 405);

    const authorization = request.headers.get('Authorization') ?? '';
    let uid;
    try {
      if (!authorization.startsWith('Bearer ')) return send({ error: 'unauthenticated' }, 401);
      const { payload } = await jwtVerify(authorization.slice(7), firebaseKeys, {
        algorithms: ['RS256'],
        audience: env.FIREBASE_PROJECT,
        issuer: `https://securetoken.google.com/${env.FIREBASE_PROJECT}`,
        requiredClaims: ['exp', 'iat', 'auth_time', 'sub'],
        maxTokenAge: '1h',
      });
      if (!payload.sub || typeof payload.auth_time !== 'number' ||
          payload.auth_time > Math.floor(Date.now() / 1000)) {
        return send({ error: 'unauthenticated' }, 401);
      }
      uid = payload.sub;
    } catch {
      return send({ error: 'unauthenticated' }, 401);
    }

    const limit = path === '/receipt' ? env.OCR_RATE_LIMIT : env.CHAT_RATE_LIMIT;
    const { success } = await limit.limit({ key: uid });
    if (!success) return send({ error: 'rate_limited' }, 429);
    if (path === '/receipt') return scanReceipt(request, env, send);

    let input;
    try {
      const body = await request.text();
      if (body.length > 26000) return send({ error: 'request_too_large' }, 413);
      input = JSON.parse(body);
    } catch {
      return send({ error: 'invalid_request' }, 400);
    }
    if (typeof input?.message !== 'string' || !input.message.trim() ||
        input.message.length > 1500 || typeof input.context !== 'string' ||
        input.context.length > 20000) {
      return send({ error: 'invalid_request' }, 400);
    }
    if (!env.GROQ_API_KEY) return send({ error: 'service_unavailable' }, 503);

    try {
      const result = await fetch(groqEndpoint, {
        method: 'POST',
        headers: {
          Authorization: `Bearer ${env.GROQ_API_KEY}`,
          'Content-Type': 'application/json',
        },
        body: JSON.stringify({
          model: 'openai/gpt-oss-20b',
          reasoning_effort: 'low',
          max_completion_tokens: 1600,
          response_format: { type: 'json_object' },
          messages: [
            { role: 'system', content: input.context },
            { role: 'user', content: input.message },
          ],
        }),
        signal: AbortSignal.timeout(25000),
      });
      if (!result.ok) return send({ error: 'groq_unavailable' }, result.status === 429 ? 429 : 502);
      const completion = await result.json();
      const reply = JSON.parse(completion.choices[0].message.content);
      if (typeof reply?.reply !== 'string' || !reply.reply.trim()) {
        return send({ error: 'invalid_groq_response' }, 502);
      }
      const data = reply.extracted_data;
      const validTransaction = data?.is_complete === true &&
        Number.isFinite(data.amount) && data.amount > 0 &&
        ['income', 'expense'].includes(data.type);
      return send({ reply: reply.reply, extracted_data: validTransaction ? data : null });
    } catch {
      return send({ error: 'groq_unavailable' }, 502);
    }
  },
};

async function scanReceipt(request, env, send) {
  if (!env.OCR_SPACE_API_KEY) return send({ error: 'service_unavailable' }, 503);
  if (request.headers.get('Content-Type') !== 'image/jpeg' || !request.body) {
    return send({ error: 'invalid_image' }, 415);
  }

  const maxBytes = 900000;
  const reader = request.body.getReader();
  const chunks = [];
  let size = 0;
  try {
    for (;;) {
      const { value, done } = await reader.read();
      if (done) break;
      size += value.byteLength;
      if (size > maxBytes) {
        await reader.cancel();
        return send({ error: 'image_too_large' }, 413);
      }
      chunks.push(value);
    }
    const image = new Blob(chunks, { type: 'image/jpeg' });
    const prefix = new Uint8Array(await image.slice(0, 3).arrayBuffer());
    if (prefix[0] !== 255 || prefix[1] !== 216 || prefix[2] !== 255) {
      return send({ error: 'invalid_image' }, 415);
    }
    const form = new FormData();
    form.set('file', image, 'receipt.jpg');
    form.set('OCREngine', '2');
    form.set('language', 'auto');
    const response = await fetch('https://api.ocr.space/parse/image', {
      method: 'POST',
      headers: { apikey: env.OCR_SPACE_API_KEY },
      body: form,
      signal: AbortSignal.timeout(25000),
    });
    if (!response.ok) return send({ error: 'ocr_unavailable' }, response.status === 429 ? 429 : 502);
    const result = await response.json();
    const parsedText = result.ParsedResults?.[0]?.ParsedText;
    if (result.IsErroredOnProcessing) return send({ error: 'ocr_unavailable' }, 502);
    if (typeof parsedText !== 'string' || !parsedText.trim()) {
      return send({ error: 'no_text' }, 422);
    }
    return send({ text: parsedText });
  } catch {
    return send({ error: 'ocr_unavailable' }, 502);
  }
}
