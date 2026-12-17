// ============================================================
//  Nodo "Respuesta de pago" (Code)
//  Devuelve al navegador el enlace de pago de Mercado Pago
//  o el motivo por el que no se pudo crear.
// ============================================================
const v = $('Validar reserva').first().json;
if (!v.ok) {
  return [{ json: { ok: false, error: v.error } }];
}

const r = $input.first().json || {};
const url = v.sandbox ? (r.sandbox_init_point || r.init_point) : (r.init_point || r.sandbox_init_point);

if (!url) {
  const detalle = (r.error && (r.error.message || r.error.description)) || r.message || '';
  return [{ json: { ok: false, error: 'Mercado Pago no pudo crear el pago. ' + detalle } }];
}

return [{
  json: {
    ok: true,
    reserva: v.reserva,
    url,
    preferenceId: r.id,
    tour: v.tour.nombre,
    fecha: v.fecha,
    personas: v.personas,
    total: v.total
  }
}];
