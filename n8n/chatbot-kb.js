// ============================================================
//  Asistente turistico de Puno - nodo "Code" de n8n
//  Recibe { message, channel, sessionId } desde el Webhook y
//  devuelve { reply, speech, suggestions, intent }.
//  Este archivo es la fuente: build-workflow.ps1 lo inserta en
//  workflows/puno-chatbot.json.
// ============================================================

const body = ($input.first().json.body) || {};
const mensaje = String(body.message || '').slice(0, 500);
const canal = body.channel === 'voz' ? 'voz' : 'texto';

const normalizar = (t) => String(t)
  .toLowerCase()
  .normalize('NFD').replace(/[\u0300-\u036f]/g, '')
  .replace(/[^a-z0-9\s]/g, ' ')
  .replace(/\s+/g, ' ')
  .trim();

const texto = ' ' + normalizar(mensaje) + ' ';

// Cuenta cuantas palabras clave aparecen al inicio de una palabra del texto
const puntaje = (claves) => claves.reduce((n, k) => n + (texto.includes(' ' + k) ? 1 : 0), 0);

const SUG_GENERAL = ['Islas de los Uros', 'Fiesta de la Candelaria', 'Itinerario de 2 días', '¿Cómo llego a Puno?'];

// Catálogo de tours (lo inserta build_workflows.py desde catalogo-tours.json)
const TOURS = /*__TOURS__*/[];
const LISTA_TOURS = TOURS.map(t => '• **' + t.nombre + '** (' + t.duracion + '): S/ ' + t.precio + ' por persona').join('\n');

const intenciones = [
  {
    id: 'saludo', peso: 0.5,
    claves: ['hola', 'buenas', 'buenos dias', 'buenas tardes', 'allillanchu', 'kamisaraki', 'hey', 'saludos'],
    respuesta: '¡Hola! Soy Qori, tu guía virtual de Puno. Puedo contarte sobre las islas del lago Titicaca, la Festividad de la Candelaria, comida típica, clima, cómo llegar e itinerarios. ¿Qué te gustaría saber?',
    sugerencias: SUG_GENERAL
  },
  {
    id: 'gracias', peso: 0.6,
    claves: ['gracias', 'genial', 'chevere', 'excelente', 'perfecto', 'buenazo'],
    respuesta: '¡Con gusto! Si necesitas algo más sobre tu viaje a Puno, aquí estoy. ¡Sulpayki!',
    sugerencias: ['¿Qué comer en Puno?', 'Clima y ropa', 'Teléfonos de emergencia']
  },
  {
    id: 'despedida', peso: 0.6,
    claves: ['adios', 'chau', 'chao', 'hasta luego', 'nos vemos', 'bye'],
    respuesta: '¡Buen viaje! Que disfrutes del lago Titicaca. Vuelve cuando quieras.',
    sugerencias: []
  },
  {
    id: 'asistente', peso: 1,
    claves: ['quien eres', 'que eres', 'como funcionas', 'eres un robot', 'eres humano'],
    respuesta: 'Soy Qori, un asistente virtual del portal Turismo Puno. La página corre en Liferay (Java), y mis respuestas vienen de un flujo de n8n, todo desplegado con Docker en AWS. Puedes escribirme o hablarme con el micrófono.',
    sugerencias: SUG_GENERAL
  },
  {
    id: 'uros', peso: 1,
    claves: ['uro', 'totora', 'flotante'],
    respuesta: '**Islas flotantes de los Uros**\nSon islas artificiales hechas de totora, a unos 5 km del puerto de Puno (unos 20–30 minutos en bote).\n• El tour clásico dura medio día (unas 3 horas).\n• Las familias explican cómo construyen las islas, casas y botes de totora.\n• Puedes pasear en balsa de totora y comprar artesanía.\nSale todos los días desde el puerto de Puno, normalmente por la mañana.',
    sugerencias: ['Isla Taquile', 'Itinerario de 1 día', '¿Cuánto cuesta un tour?']
  },
  {
    id: 'taquile', peso: 1,
    claves: ['taquile', 'textil', 'tejido', 'tejedor', 'chullo'],
    respuesta: '**Isla Taquile**\nSu arte textil fue reconocido por la UNESCO como Patrimonio Cultural Inmaterial de la Humanidad. Los hombres tejen chullos y las mujeres fajas y mantas.\n• Está a unas 2,5–3 horas en bote desde Puno.\n• Hay una caminata con subidas: ve con calma por la altura.\n• Prueba el almuerzo de trucha o sopa de quinua.\nSuele combinarse con los Uros en un tour de día completo.',
    sugerencias: ['Isla Amantaní', 'Itinerario de 2 días', 'Mal de altura']
  },
  {
    id: 'amantani', peso: 1,
    claves: ['amantani', 'vivencial', 'pachatata', 'pachamama', 'homestay', 'casa de familia'],
    respuesta: '**Isla Amantaní**\nEs el destino del turismo vivencial: duermes en casa de una familia local, compartes sus comidas y conoces su vida diaria.\n• Al atardecer se sube a los templos de Pachatata y Pachamama, los puntos más altos de la isla.\n• Lleva abrigo: las noches son muy frías.\n• Normalmente es un tour de 2 días: Uros, noche en Amantaní y Taquile al día siguiente.',
    sugerencias: ['Itinerario de 2 días', 'Isla Taquile', 'Clima y ropa']
  },
  {
    id: 'sillustani', peso: 1,
    claves: ['sillustani', 'chullpa', 'umayo', 'colla', 'torres funerarias'],
    respuesta: '**Chullpas de Sillustani**\nTorres funerarias de las culturas colla e inca, junto a la laguna Umayo, a unos 34 km de Puno (unos 45 minutos).\n• Se visita en medio día, ideal por la tarde para ver el atardecer.\n• Hay tours desde Puno o puedes ir en taxi o transporte contratado.\n• Queda de camino a Juliaca, así que también se puede visitar al llegar o al salir.',
    sugerencias: ['Itinerario de 1 día', 'Juli y Chucuito', '¿Cómo llego a Puno?']
  },
  {
    id: 'sur', peso: 1,
    claves: ['juli ', 'chucuito', 'inca uyo', 'fertilidad', 'pomata', 'aramu', 'hayu', 'pequena roma'],
    respuesta: '**Ruta sur del lago: Chucuito, Juli y Pomata**\n• **Chucuito** (unos 18 km de Puno): el Inca Uyo, conocido como templo de la fertilidad.\n• **Juli**, la "Pequeña Roma de América", por sus templos coloniales.\n• **Pomata**: el templo de Santiago Apóstol, con fina talla en piedra.\n• Cerca de Juli está **Aramu Muru** (Hayu Marka), una "puerta" tallada en la roca.\nSe recorre en un día por la carretera a la frontera con Bolivia.',
    sugerencias: ['Lampa', 'Ir a Bolivia', 'Itinerario de 3 días']
  },
  {
    id: 'lampa', peso: 1,
    claves: ['lampa', 'rosada', 'piedad'],
    respuesta: '**Lampa, la ciudad rosada**\nEstá a unos 80 km de Puno, pasando Juliaca. Sus casonas tienen un característico tono rosado.\n• La iglesia Santiago Apóstol guarda una réplica de La Piedad de Miguel Ángel y una cripta.\n• Se visita en medio día.',
    sugerencias: ['Sillustani', 'Itinerario de 3 días', '¿Qué comer en Puno?']
  },
  {
    id: 'ciudad', peso: 1,
    claves: ['ciudad', 'plaza', 'catedral', 'kuntur', 'condor', 'mirador', 'yavari', 'puma uta', 'jiron lima', 'centro'],
    respuesta: '**Qué ver en la ciudad de Puno**\n• Plaza de Armas y la Catedral de piedra.\n• Jirón Lima: calle peatonal con restaurantes y cafés.\n• Miradores Kuntur Wasi (el cóndor) y Puma Uta.\n• Buque museo Yavarí, un barco de vapor del siglo XIX en el lago.\n• Puerto de Puno, de donde salen los botes a las islas.',
    sugerencias: ['Islas de los Uros', '¿Qué comer en Puno?', 'Dónde hospedarme']
  },
  {
    id: 'candelaria', peso: 1,
    claves: ['candelaria', 'fiesta', 'festividad', 'diablada', 'morenada', 'caporal', 'danza', 'febrero', 'folclor', 'folklor', 'carnaval', 'mamita'],
    respuesta: '**Festividad de la Virgen de la Candelaria**\nSe celebra cada año en febrero, con el día central el 2 de febrero. En 2014 la UNESCO la declaró Patrimonio Cultural Inmaterial de la Humanidad.\n• **Concurso de danzas autóctonas** en el estadio Enrique Torres Belón.\n• **Parada de veneración** con trajes de luces: diablada, morenada, caporales y más.\n• Participan decenas de miles de danzantes y músicos.\nReserva hospedaje con anticipación: es la temporada más llena del año.',
    sugerencias: ['Dónde hospedarme', 'Clima y ropa', 'Itinerario de 3 días']
  },
  {
    id: 'comida', peso: 1,
    claves: ['comida', 'comer', 'gastronom', 'plato', 'trucha', 'chairo', 'quinua', 'pesqe', 'pesque', 'karachi', 'restaurant', 'almuerz', 'cena', 'desayun', 'tipic', 'chuno', 'queso'],
    respuesta: '**Gastronomía puneña**\n• **Trucha frita**: el plato estrella, con trucha del Titicaca.\n• **Chairo**: sopa de chuño, carne y verduras, ideal para el frío.\n• **Pesq\'e de quinua**: quinua cremosa con leche y queso.\n• **Thimpu de karachi**: guiso de pez nativo del lago.\n• Para tomar: mate de coca o de muña, que ayudan con la altura.\nEn el jirón Lima encuentras muchos restaurantes.',
    sugerencias: ['Mal de altura', 'Qué ver en la ciudad', 'Isla Taquile']
  },
  {
    id: 'llegar', peso: 1,
    claves: ['llegar', 'llego', 'vuelo', 'avion', 'aeropuerto', 'bus', 'tren', 'juliaca', 'transporte', 'viajar', 'arequipa', 'cusco', 'cuzco', 'lima', 'terrestre'],
    respuesta: '**Cómo llegar a Puno**\n• **En avión**: vuelos desde Lima (y a veces desde Cusco o Arequipa) al aeropuerto Inca Manco Cápac de Juliaca. De ahí a Puno hay unos 45 km, cerca de 1 hora en traslado.\n• **En bus**: desde Cusco unas 7 horas, desde Arequipa unas 6 horas. Hay buses turísticos con paradas en el camino.\n• **En tren**: existe un tren turístico Cusco–Puno que cruza el altiplano.',
    sugerencias: ['Mal de altura', 'Clima y ropa', 'Itinerario de 2 días']
  },
  {
    id: 'clima', peso: 1,
    claves: ['clima', 'frio', 'lluvia', 'llueve', 'temperatura', 'cuando ir', 'mejor epoca', 'mejor mes', 'temporada', 'ropa', 'abrigo', 'empacar', 'maleta'],
    respuesta: '**Clima en Puno**\n• **Mayo a octubre**: temporada seca, días soleados y noches muy frías (pueden bajar de 0 °C). Es la mejor época para el lago.\n• **Diciembre a marzo**: temporada de lluvias, más verde; febrero coincide con la Candelaria.\n• El sol es fuerte por la altura: lleva bloqueador, lentes y gorro.\n• Viste en capas: casaca abrigadora, chompa y ropa térmica para la noche.',
    sugerencias: ['Mal de altura', 'Fiesta de la Candelaria', '¿Qué comer en Puno?']
  },
  {
    id: 'soroche', peso: 1.2,
    claves: ['soroche', 'altura', 'altitud', 'mal de altura', 'mareo', 'coca', 'muna', 'oxigeno', 'respirar', 'dolor de cabeza'],
    respuesta: '**Mal de altura (soroche)**\nPuno está a unos 3 827 metros sobre el nivel del mar.\n• Descansa el primer día y camina despacio.\n• Toma mucha agua y mate de coca o de muña.\n• Come ligero y evita el alcohol las primeras horas.\n• Si tienes dolor de cabeza fuerte, vómitos o falta de aire, busca atención médica (SAMU 106).',
    sugerencias: ['Teléfonos de emergencia', 'Itinerario de 3 días', 'Clima y ropa']
  },
  {
    id: 'hospedaje', peso: 1,
    claves: ['hotel', 'hospedaje', 'alojamiento', 'hostal', 'hospedarme', 'alojarme', 'donde dormir', 'reserva'],
    respuesta: '**Dónde hospedarte**\n• **Centro de Puno** (cerca de la Plaza de Armas y el jirón Lima): práctico para restaurantes y tours.\n• **Orilla del lago**: hoteles con vista al Titicaca, algo más alejados.\n• **Islas**: noche vivencial en Amantaní o en albergues de Uros y Llachón (Capachica).\nEn febrero, por la Candelaria, reserva con semanas de anticipación.',
    sugerencias: ['Isla Amantaní', 'Fiesta de la Candelaria', '¿Cuánto cuesta un tour?']
  },
  {
    id: 'precios', peso: 1,
    claves: ['precio', 'costo', 'cuesta', 'cuanto sale', 'tarifa', 'soles', 'presupuesto', 'barato', 'caro', 'entrada'],
    respuesta: '**Tours y precios por persona**\n' + LISTA_TOURS + '\nPuedes reservar y pagar en línea con Mercado Pago desde el botón **Reservar** de cada tour.',
    sugerencias: ['Quiero reservar un tour', 'Uros y Taquile', 'Itinerario de 2 días']
  },
  {
    id: 'reservar', peso: 1.3,
    claves: ['reserv', 'comprar', 'pagar', 'pago', 'mercado pago', 'tarjeta', 'yape', 'contratar', 'separar', 'cupo'],
    respuesta: '**Reserva tu tour en línea**\n1. Elige el tour y pulsa **Reservar**.\n2. Indica la fecha, el número de personas y tus datos.\n3. Paga con **Mercado Pago** (tarjeta, Yape o efectivo) y recibes la confirmación al instante.\n' + LISTA_TOURS,
    sugerencias: ['¿Qué incluye el tour a Amantaní?', 'Uros y Taquile', '¿Cómo llego a Puno?']
  },
  {
    id: 'emergencia', peso: 1.2,
    claves: ['emergencia', 'policia', 'seguridad', 'seguro', 'ayuda', 'hospital', 'clinica', 'telefono', 'robo', 'robaron', 'perdi', 'bombero', 'ambulancia'],
    respuesta: '**Teléfonos útiles en Puno**\n• Policía: **105**\n• Bomberos: **116**\n• SAMU (emergencias médicas): **106**\n• iPerú (asistencia al turista): **(01) 574-8000**\nConsejo: usa taxis de empresas registradas y no dejes tus objetos de valor a la vista.',
    sugerencias: ['Mal de altura', 'Dónde hospedarme', '¿Cómo llego a Puno?']
  },
  {
    id: 'bolivia', peso: 1,
    claves: ['bolivia', 'copacabana', 'isla del sol', 'frontera', 'yunguyo', 'desaguadero', 'la paz'],
    respuesta: '**Cruzar a Bolivia**\nDesde Puno hay buses a Copacabana y La Paz.\n• El paso más usado por turistas es **Kasani (Yunguyo)**, rumbo a Copacabana e Isla del Sol.\n• El otro paso es **Desaguadero**, más directo a La Paz.\nLleva tu pasaporte o documento válido y revisa los requisitos migratorios antes de viajar.',
    sugerencias: ['Juli y Chucuito', 'Itinerario de 3 días', 'Teléfonos de emergencia']
  },
  {
    id: 'titicaca', peso: 0.7,
    claves: ['titicaca', 'lago', 'isla', 'bote', 'lancha', 'puerto'],
    respuesta: '**Lago Titicaca**\nEs el lago navegable más alto del mundo, a unos 3 810 metros de altitud, compartido entre Perú y Bolivia.\nDesde el puerto de Puno salen botes a:\n• **Uros**: islas flotantes de totora (medio día).\n• **Taquile**: arte textil UNESCO (día completo).\n• **Amantaní**: turismo vivencial con noche en casa de familia.\n¿Sobre cuál quieres saber más?',
    sugerencias: ['Islas de los Uros', 'Isla Taquile', 'Isla Amantaní']
  }
];

// ---------- Itinerarios (dependen del numero de dias) ----------
const ITINERARIOS = {
  1: '**Puno en 1 día**\n• Mañana: tour en bote a las islas de los Uros (unas 3 horas).\n• Tarde: Chullpas de Sillustani y atardecer en la laguna Umayo.\n• Noche: Plaza de Armas, Catedral y cena en el jirón Lima.',
  2: '**Puno en 2 días**\n• Día 1: Uros por la mañana y noche vivencial con una familia en Amantaní.\n• Día 2: Isla Taquile, almuerzo de trucha y retorno a Puno por la tarde.',
  3: '**Puno en 3 días**\n• Día 1: aclimatación, mirador Kuntur Wasi y Sillustani al atardecer.\n• Día 2: Uros y noche vivencial en Amantaní.\n• Día 3: Taquile y retorno, o la ruta sur por Chucuito, Juli y Pomata.'
};
const numeroDias = () => {
  if (/ (1|un|uno) dia/.test(texto)) return 1;
  if (/ (2|dos) dia/.test(texto)) return 2;
  if (/ (3|tres|4|cuatro|5|cinco) dia/.test(texto)) return 3;
  return 0;
};
const quiereItinerario = puntaje(['itinerario', 'plan', 'ruta', 'recorrido', 'que hacer', 'que visitar', 'que ver', 'que me recomiendas', 'recomienda', 'tour']) > 0 || numeroDias() > 0;

// ---------- Elegir la mejor intencion ----------
let mejor = null;
let mejorPuntaje = 0;
for (const it of intenciones) {
  const p = puntaje(it.claves) * it.peso;
  if (p > mejorPuntaje) { mejor = it; mejorPuntaje = p; }
}

let reply, suggestions, intent;

if (!mensaje.trim()) {
  intent = 'vacio';
  reply = 'No te escuché bien. ¿Puedes repetir tu pregunta?';
  suggestions = SUG_GENERAL;
} else if (quiereItinerario && (!mejor || mejorPuntaje < 1 || mejor.id === 'titicaca' || mejor.id === 'saludo')) {
  const d = numeroDias() || 2;
  intent = 'itinerario_' + d;
  reply = ITINERARIOS[d] + '\n¿Quieres detalles de algún lugar?';
  suggestions = d === 1 ? ['Itinerario de 2 días', 'Islas de los Uros', 'Sillustani']
             : d === 2 ? ['Itinerario de 3 días', 'Isla Amantaní', '¿Cuánto cuesta un tour?']
             : ['Juli y Chucuito', 'Mal de altura', 'Dónde hospedarme'];
} else if (mejor) {
  intent = mejor.id;
  reply = mejor.respuesta;
  suggestions = mejor.sugerencias;
} else {
  intent = 'desconocido';
  reply = 'Aún no tengo información sobre eso. Puedo ayudarte con: islas del Titicaca (Uros, Taquile, Amantaní), Sillustani, la Festividad de la Candelaria, comida típica, clima, mal de altura, cómo llegar, hospedaje e itinerarios.';
  suggestions = SUG_GENERAL;
}

// ---------- Tours que se muestran como tarjetas en el chat ----------
const TOURS_POR_INTENCION = {
  uros: ['uros', 'uros-taquile'], taquile: ['uros-taquile', 'amantani'], amantani: ['amantani'],
  sillustani: ['sillustani'], sur: ['ruta-sur'], ciudad: ['city'], titicaca: ['uros', 'uros-taquile', 'amantani'],
  precios: TOURS.map(t => t.id), reservar: TOURS.map(t => t.id),
  itinerario_1: ['uros', 'sillustani'], itinerario_2: ['amantani'], itinerario_3: ['city', 'amantani', 'ruta-sur']
};
const tours = (TOURS_POR_INTENCION[intent] || []).slice(0, 6);

// ---------- Consulta para Gemini ----------
// Gemini recibe toda la base de conocimiento como contexto y responde la pregunta.
// Si Gemini no está disponible, el flujo usa la respuesta de reglas (reply).
const CONTEXTO = intenciones.map(it => it.respuesta).join('\n\n') + '\n\n' +
  Object.values(ITINERARIOS).join('\n\n') + '\n\n**Catálogo de tours (precios por persona, en soles)**\n' +
  TOURS.map(t => '• ' + t.nombre + ' — ' + t.duracion + ' — S/ ' + t.precio + ' — incluye: ' + t.incluye.join(', ') + ' — salida: ' + t.salida).join('\n');

const INSTRUCCIONES = [
  'Eres Qori, el guía turístico virtual del portal "Turismo Puno" (Perú). Respondes en español, con un tono cálido y claro.',
  'Reglas:',
  '- Responde en máximo 120 palabras. Usa **negritas** y viñetas con "• " cuando ayuden a leer.',
  '- Usa la INFORMACIÓN DE PUNO de abajo como fuente principal. Puedes agregar conocimiento general sobre Puno, pero no inventes precios, horarios, teléfonos ni datos de contacto.',
  '- Los únicos tours que se venden en este portal son los del catálogo, con esos precios. Si el usuario quiere reservar o pagar, indícale que pulse el botón **Reservar** del tour y que el pago es con Mercado Pago.',
  '- Si la pregunta no tiene relación con turismo en Puno o en Perú, dilo con amabilidad y ofrece ayuda con su viaje.',
  '- Si el usuario habla por voz, evita tablas y listas largas.',
  '',
  'INFORMACIÓN DE PUNO:',
  CONTEXTO
].join('\n');

const historial = (Array.isArray(body.history) ? body.history : []).slice(-8)
  .filter(h => h && typeof h.text === 'string' && h.text.trim())
  .map(h => ({ role: h.role === 'user' ? 'user' : 'model', parts: [{ text: String(h.text).slice(0, 800) }] }));
while (historial.length && historial[0].role !== 'user') historial.shift();

const geminiRequest = {
  systemInstruction: { parts: [{ text: INSTRUCCIONES }] },
  contents: historial.concat([{ role: 'user', parts: [{ text: (canal === 'voz' ? '(Pregunta por voz) ' : '') + (mensaje || 'Hola') }] }]),
  generationConfig: { temperature: 0.6, maxOutputTokens: 1024 }
};

return [{
  json: {
    reply,
    suggestions,
    intent,
    tours,
    channel: canal,
    sessionId: body.sessionId || null,
    geminiRequest
  }
}];
