// ============================================================
//  Nodo "Estado del pago" (Code)
//  Resume el pago consultado en Mercado Pago para mostrarlo en la
//  página de confirmación (sin exponer los datos del comprador).
// ============================================================
const p = $input.first().json || {};
if (!p.id || p.error || !p.status) {
  return [{ json: { ok: false, error: 'No se encontró el pago en Mercado Pago.' } }];
}

const item = ((p.additional_info || {}).items || [])[0] || {};
const ESTADOS = {
  approved: 'Aprobado', pending: 'Pendiente', in_process: 'En revisión', rejected: 'Rechazado',
  cancelled: 'Cancelado', refunded: 'Devuelto', authorized: 'Autorizado'
};

return [{
  json: {
    ok: true,
    id: p.id,
    estado: p.status,
    estadoTexto: ESTADOS[p.status] || p.status,
    detalle: p.status_detail,
    monto: p.transaction_amount,
    moneda: p.currency_id,
    reserva: p.external_reference,
    tour: item.title || p.description || '',
    metodo: p.payment_method_id,
    fecha: p.date_approved || p.date_created
  }
}];
