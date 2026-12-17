// ============================================================
//  Nodos de la notificación de Mercado Pago (webhook)
//  1) "Leer notificación": obtiene el id del pago que avisa MP.
//  2) "Registrar pago": guarda un resumen en los datos del flujo.
// ============================================================

// ---- LEER ----
const w = $input.first().json || {};
const q = w.query || {};
const b = w.body || {};
const tipo = b.type || q.type || q.topic || '';
const id = (b.data && b.data.id) || q['data.id'] || q.id || '';
if (tipo !== 'payment' || !id) {
  return [];   // otras notificaciones (merchant_order, pruebas) no se procesan
}
return [{ json: { paymentId: String(id) } }];

// ---- REGISTRAR ---- (separado por build_workflows.py)
//@@REGISTRAR@@
const p = $input.first().json || {};
if (!p.id) return [{ json: { registrado: false, motivo: 'pago no encontrado' } }];

const datos = $getWorkflowStaticData('global');
datos.pagos = Array.isArray(datos.pagos) ? datos.pagos : [];
const resumen = {
  id: p.id,
  estado: p.status,
  monto: p.transaction_amount,
  moneda: p.currency_id,
  reserva: p.external_reference,
  tour: (((p.additional_info || {}).items || [])[0] || {}).title || p.description || '',
  fecha: p.date_approved || p.date_created,
  recibido: new Date().toISOString()
};
datos.pagos = [resumen].concat(datos.pagos.filter(x => x.id !== p.id)).slice(0, 200);

return [{ json: Object.assign({ registrado: true, totalRegistrados: datos.pagos.length }, resumen) }];
