// ============================================================
//  Nodo "Combinar respuesta" (Code) del flujo del asistente
//  Entrada: la salida del nodo HTTP "Gemini" (o su error).
//  Usa el texto de Gemini y, si no hay, la respuesta por reglas.
// ============================================================
const base = $('Base de conocimiento Puno').first().json;
const g = $input.first().json || {};

let texto = '';
try {
  const partes = (((g.candidates || [])[0] || {}).content || {}).parts || [];
  texto = partes.map(p => p.text || '').join('').trim();
} catch (e) { texto = ''; }

const usarGemini = texto.length > 0;
const reply = usarGemini ? texto : base.reply;

// Versión para leer en voz alta: sin markdown ni viñetas
const speech = reply
  .replace(/\*\*|__|`|#+\s?/g, '')
  .replace(/^\s*[•\-*]\s*/gm, '')
  .replace(/\n+/g, '. ')
  .replace(/\.\s*\./g, '.')
  .replace(/:\./g, ':')
  .trim();

return [{
  json: {
    reply,
    speech,
    suggestions: base.suggestions,
    intent: base.intent,
    tours: base.tours,
    engine: usarGemini ? 'gemini' : 'reglas',
    geminiError: usarGemini ? null : ((g.error && (g.error.message || g.error)) || null),
    channel: base.channel,
    sessionId: base.sessionId,
    timestamp: new Date().toISOString()
  }
}];
