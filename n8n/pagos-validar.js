// ============================================================
//  Nodo "Validar reserva" (Code) del flujo de pagos
//  Recibe { tourId, fecha, personas, nombre, email, telefono }
//  y arma la "preferencia" de pago de Mercado Pago (Checkout Pro).
//  El precio se toma del catálogo del servidor, nunca del navegador.
// ============================================================
const TOURS = /*__TOURS__*/[];
const b = $input.first().json.body || {};

const tour = TOURS.find(t => t.id === b.tourId);
const personas = parseInt(b.personas, 10);
const nombre = String(b.nombre || '').trim().slice(0, 80);
const email = String(b.email || '').trim().slice(0, 120);
const telefono = String(b.telefono || '').trim().slice(0, 20);
const fecha = String(b.fecha || '').trim();

// Fecha de hoy en Lima (UTC-5)
const hoy = new Date(Date.now() - 5 * 3600 * 1000).toISOString().slice(0, 10);
const limite = new Date(Date.now() + 365 * 86400 * 1000).toISOString().slice(0, 10);

let error = null;
if (!tour) error = 'Elige un tour válido.';
else if (!/^\d{4}-\d{2}-\d{2}$/.test(fecha) || fecha < hoy || fecha > limite) error = 'Elige una fecha desde hoy y dentro de los próximos 12 meses.';
else if (!(personas >= 1 && personas <= 15)) error = 'El número de personas debe estar entre 1 y 15.';
else if (nombre.length < 3) error = 'Escribe tu nombre completo.';
else if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) error = 'Escribe un correo electrónico válido.';
else if (!$env.MP_ACCESS_TOKEN) error = 'La pasarela de pagos aún no está configurada en el servidor.';

const base = String($env.PUBLIC_URL || '').replace(/\/$/, '');
const reserva = 'TP-' + Date.now().toString(36).toUpperCase() + '-' + Math.random().toString(36).slice(2, 6).toUpperCase();
const total = tour ? tour.precio * (personas || 0) : 0;

const preference = tour ? {
  items: [{
    id: tour.id,
    title: tour.nombre + ' (' + fecha + ')',
    description: tour.duracion + ' · ' + personas + ' persona(s)',
    quantity: personas,
    currency_id: 'PEN',
    unit_price: tour.precio
  }],
  payer: { name: nombre, email },
  back_urls: {
    success: base + '/?pago=exito',
    failure: base + '/?pago=error',
    pending: base + '/?pago=pendiente'
  },
  auto_return: 'approved',
  external_reference: reserva,
  notification_url: base + '/webhook/mp-notificacion',
  statement_descriptor: 'TURISMO PUNO',
  metadata: { reserva, tour_id: tour.id, fecha, personas, telefono }
} : null;

return [{
  json: {
    ok: !error,
    error,
    reserva,
    tour: tour ? { id: tour.id, nombre: tour.nombre, precio: tour.precio } : null,
    fecha,
    personas,
    total,
    sandbox: String($env.MP_ACCESS_TOKEN || '').startsWith('TEST-'),
    preference
  }
}];
