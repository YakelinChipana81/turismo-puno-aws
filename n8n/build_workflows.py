"""Genera n8n/workflows/puno-chatbot.json (4 flujos) y sincroniza el catálogo de tours.

Uso:  python n8n/build_workflows.py

- Inserta catalogo-tours.json en el código de los nodos (marcador /*__TOURS__*/[]).
- Copia el mismo catálogo en la vista del portlet (entre las marcas @@TOURS@@).
"""
import json
import re
import uuid
from pathlib import Path

N8N = Path(__file__).resolve().parent
RAIZ = N8N.parent
VISTA = RAIZ / 'liferay-portlet' / 'src' / 'main' / 'resources' / 'puno' / 'vista.html'
SALIDA = N8N / 'workflows' / 'puno-chatbot.json'

tours = json.loads((N8N / 'catalogo-tours.json').read_text(encoding='utf-8'))
TOURS_JS = json.dumps(tours, ensure_ascii=False)


def js(nombre: str) -> str:
    codigo = (N8N / nombre).read_text(encoding='utf-8')
    return codigo.replace('/*__TOURS__*/[]', TOURS_JS)


def nid(*partes) -> str:
    return str(uuid.uuid5(uuid.NAMESPACE_URL, 'puno-turismo/' + '/'.join(partes)))


def webhook(flujo, nombre, ruta, metodo='POST', responde_nodo=True, x=0):
    params = {'httpMethod': metodo, 'path': ruta, 'options': {'allowedOrigins': '*'}}
    if responde_nodo:
        params['responseMode'] = 'responseNode'
    return {'parameters': params, 'id': nid(flujo, nombre), 'name': nombre,
            'type': 'n8n-nodes-base.webhook', 'typeVersion': 2, 'position': [x, 0],
            'webhookId': nid(flujo, nombre, 'webhook')}


def code(flujo, nombre, codigo, x):
    return {'parameters': {'jsCode': codigo}, 'id': nid(flujo, nombre), 'name': nombre,
            'type': 'n8n-nodes-base.code', 'typeVersion': 2, 'position': [x, 0]}


def http(flujo, nombre, url, cabecera, valor, x, metodo='GET', cuerpo=None, timeout=15000, y=0):
    params = {'url': url, 'sendHeaders': True,
              'headerParameters': {'parameters': [{'name': cabecera, 'value': valor}]},
              'options': {'timeout': timeout}}
    if metodo != 'GET':
        params['method'] = metodo
    if cuerpo:
        params.update({'sendBody': True, 'specifyBody': 'json', 'jsonBody': cuerpo})
    return {'parameters': params, 'id': nid(flujo, nombre), 'name': nombre,
            'type': 'n8n-nodes-base.httpRequest', 'typeVersion': 4.2, 'position': [x, y],
            'onError': 'continueRegularOutput'}


def responder(flujo, nombre, x):
    return {'parameters': {'respondWith': 'firstIncomingItem', 'options': {}}, 'id': nid(flujo, nombre),
            'name': nombre, 'type': 'n8n-nodes-base.respondToWebhook', 'typeVersion': 1.1, 'position': [x, 0]}


def cadena(*nombres):
    """Conexiones lineales a -> b -> c."""
    return {a: {'main': [[{'node': b, 'type': 'main', 'index': 0}]]} for a, b in zip(nombres, nombres[1:])}


def flujo(wid, nombre, nodos, conexiones):
    return {'id': wid, 'name': nombre, 'active': False, 'nodes': nodos, 'connections': conexiones,
            'settings': {'executionOrder': 'v1', 'timezone': 'America/Lima'}, 'pinData': {}}


MP_AUTH = '=Bearer {{ $env.MP_ACCESS_TOKEN }}'

# ---------- 1. Asistente (chat + voz + Gemini) ----------
f = 'chat'
chat = flujo('punoChatbot00001', 'Asistente Turismo Puno (chat + voz + Gemini)', [
    webhook(f, 'Webhook Chat', 'puno-chat'),
    code(f, 'Base de conocimiento Puno', js('chatbot-kb.js'), 260),
    http(f, 'Gemini', "=https://generativelanguage.googleapis.com/v1beta/models/{{ $env.GEMINI_MODEL || 'gemini-3.5-flash-lite' }}:generateContent",
         'x-goog-api-key', '={{ $env.GEMINI_API_KEY }}', 520, metodo='POST',
         cuerpo='={{ JSON.stringify($json.geminiRequest) }}', timeout=25000),
    code(f, 'Combinar respuesta', js('combinar-respuesta.js'), 780),
    responder(f, 'Responder', 1040),
], cadena('Webhook Chat', 'Base de conocimiento Puno', 'Gemini', 'Combinar respuesta', 'Responder'))

# ---------- 2. Crear pago (Mercado Pago Checkout Pro) ----------
f = 'pago'
si = {'parameters': {
        'conditions': {
            'options': {'caseSensitive': True, 'leftValue': '', 'typeValidation': 'strict'},
            'conditions': [{'id': nid(f, 'cond'), 'leftValue': '={{ $json.ok }}', 'rightValue': '',
                            'operator': {'type': 'boolean', 'operation': 'true', 'singleValue': True}}],
            'combinator': 'and'},
        'options': {}},
      'id': nid(f, 'si'), 'name': '¿Reserva válida?', 'type': 'n8n-nodes-base.if', 'typeVersion': 2,
      'position': [520, 0]}
pago_con = cadena('Webhook Crear pago', 'Validar reserva', '¿Reserva válida?')
pago_con['¿Reserva válida?'] = {'main': [
    [{'node': 'Mercado Pago: crear preferencia', 'type': 'main', 'index': 0}],
    [{'node': 'Respuesta de pago', 'type': 'main', 'index': 0}]]}
pago_con.update(cadena('Mercado Pago: crear preferencia', 'Respuesta de pago', 'Responder pago'))
pagos = flujo('punoPagos0000001', 'Pagos: crear pago con Mercado Pago', [
    webhook(f, 'Webhook Crear pago', 'crear-pago'),
    code(f, 'Validar reserva', js('pagos-validar.js'), 260),
    si,
    http(f, 'Mercado Pago: crear preferencia', 'https://api.mercadopago.com/checkout/preferences',
         'Authorization', MP_AUTH, 780, metodo='POST', cuerpo='={{ JSON.stringify($json.preference) }}', y=-120),
    code(f, 'Respuesta de pago', js('pagos-respuesta.js'), 1040),
    responder(f, 'Responder pago', 1300),
], pago_con)

# ---------- 3. Estado del pago (para la página de confirmación) ----------
f = 'estado'
estado = flujo('punoPagoEstado01', 'Pagos: consultar estado', [
    webhook(f, 'Webhook Estado', 'estado-pago', metodo='GET'),
    http(f, 'Mercado Pago: consultar pago',
         "=https://api.mercadopago.com/v1/payments/{{ encodeURIComponent($json.query.payment_id || 'sin-id') }}",
         'Authorization', MP_AUTH, 260),
    code(f, 'Estado del pago', js('pagos-estado.js'), 520),
    responder(f, 'Responder estado', 780),
], cadena('Webhook Estado', 'Mercado Pago: consultar pago', 'Estado del pago', 'Responder estado'))

# ---------- 4. Notificación de Mercado Pago ----------
f = 'notif'
leer, registrar = js('pagos-notificacion.js').split('//@@REGISTRAR@@')
notif = flujo('punoPagoNotif001', 'Pagos: notificación de Mercado Pago', [
    webhook(f, 'Webhook Notificación', 'mp-notificacion', responde_nodo=False),
    code(f, 'Leer notificación', leer.strip(), 260),
    http(f, 'Mercado Pago: obtener pago', '=https://api.mercadopago.com/v1/payments/{{ $json.paymentId }}',
         'Authorization', MP_AUTH, 520),
    code(f, 'Registrar pago', registrar.strip(), 780),
], cadena('Webhook Notificación', 'Leer notificación', 'Mercado Pago: obtener pago', 'Registrar pago'))

SALIDA.parent.mkdir(parents=True, exist_ok=True)
SALIDA.write_text(json.dumps([chat, pagos, estado, notif], ensure_ascii=False, indent=2), encoding='utf-8')
print('Generado:', SALIDA, '(4 flujos)')

# ---------- Catálogo en la vista del portlet ----------
if VISTA.exists():
    html = VISTA.read_text(encoding='utf-8')
    nuevo, n = re.subn(r'(/\* @@TOURS@@ \*/).*?(/\* @@FIN_TOURS@@ \*/)',
                       lambda m: m.group(1) + TOURS_JS + m.group(2), html, flags=re.S)
    if n:
        VISTA.write_text(nuevo, encoding='utf-8')
        print('Catálogo actualizado en', VISTA.name)
    else:
        print('AVISO: la vista no tiene las marcas @@TOURS@@')
