# Turismo Puno: Liferay (Java) + n8n (chatbot y asistente de voz) + Docker Compose en AWS

Portal turístico de Puno hecho como **portlet Java para Liferay**, con un asistente virtual
("Qori") que responde por **chat y por voz**. La lógica del asistente vive en un **flujo de n8n**.
Todo se levanta con **Docker Compose** en una instancia **EC2** del AWS Academy Learner Lab.

```
                 ┌──────────────────────── EC2 (Amazon Linux 2023, t3.large) ────────────────────────┐
 Navegador ──►   │  Caddy :80/:443 (HTTPS automático con sslip.io)                                   │
 (chat + voz)    │     ├── /webhook/*  ──►  n8n :5678  (Webhook → Base de conocimiento → Respuesta)  │
                 │     └── /*          ──►  Liferay :8080  ──►  PostgreSQL                           │
                 │  portlet-builder (Maven) compila el portlet Java y lo despliega en Liferay        │
                 └───────────────────────────────────────────────────────────────────────────────────┘
```

**Voz:** el navegador convierte tu voz en texto (Web Speech API, `es-PE`), lo envía a n8n
y lee la respuesta en voz alta. Funciona en Chrome y Edge, y necesita **HTTPS**; por eso se usa
Caddy con un dominio `IP.sslip.io`.

## Estructura

| Ruta | Qué es |
|---|---|
| `liferay-portlet/` | Portlet Java (OSGi, Maven + bnd). Vista en `src/main/resources/puno/vista.html` |
| `n8n/chatbot-kb.js` | Base de conocimiento del asistente (nodo Code de n8n) |
| `n8n/build-workflow.ps1` | Genera `n8n/workflows/puno-chatbot.json` desde el `.js` |
| `docker-compose.yml` | Liferay, PostgreSQL, n8n, Caddy y el compilador del portlet |
| `deploy/aws/learner-lab.sh` | **Se ejecuta en la terminal del Learner Lab**: crea el security group y la EC2 |
| `deploy/aws/instalar.sh` | Se ejecuta dentro de la EC2: genera `.env` y hace `docker compose up` |

## Despliegue en AWS Academy Learner Lab (desde su terminal)

1. En el curso, entra a **Modules → Launch AWS Academy Learner Lab → Start Lab** y espera a que
   el punto se ponga verde.
2. Haz clic en **AWS** (abre la consola) → **S3** → **Create bucket** con un nombre único,
   por ejemplo `puno-turismo-<tu-codigo>`. Sube ahí el archivo `puno-turismo.tgz`.
3. En la **terminal** del Learner Lab, ejecuta (cambia el nombre del bucket):

   ```bash
   BUCKET=puno-turismo-tu-codigo
   aws s3 cp s3://$BUCKET/puno-turismo.tgz . && mkdir -p puno-turismo && tar -xzf puno-turismo.tgz -C puno-turismo
   cd puno-turismo && bash deploy/aws/learner-lab.sh s3://$BUCKET/puno-turismo.tgz
   ```

4. El script muestra la URL `https://X-X-X-X.sslip.io`. Espera unos **10 a 15 minutos**
   (Liferay es pesado la primera vez).

> Si usas GitHub en lugar de S3: `git clone <repo> && cd puno-turismo && bash deploy/aws/learner-lab.sh <repo>.git`

### Poner la página en Liferay (una sola vez)

1. Entra a `https://X-X-X-X.sslip.io` → **Iniciar sesión** con `test@liferay.com` / `test`
   (te pedirá cambiar la contraseña).
2. En la página de inicio, pulsa el **lápiz (Editar)** → panel **Fragmentos y widgets** →
   pestaña **Widgets** → categoría **Sample** → arrastra **Turismo Puno** a la página.
3. Opcional: quita el widget de bienvenida y pon el contenedor a ancho completo. **Publicar**.

### n8n

- Editor: `http://IP:5678`. La primera vez crea la cuenta de propietario (hazlo apenas arranque).
- El flujo **"Asistente Turismo Puno (chat + voz)"** se importa y activa solo.
- Probar desde la terminal:
  ```bash
  curl -s -X POST https://X-X-X-X.sslip.io/webhook/puno-chat \
    -H 'Content-Type: application/json' -d '{"message":"¿Cómo llego a Puno?"}'
  ```
- Para usar IA generativa, agrega en n8n un nodo **AI Agent** (OpenAI, Gemini, etc.) después de la base
  de conocimiento, para las preguntas que caen en `intent = "desconocido"`.

### Notas del Learner Lab

- La sesión dura 4 horas; al terminar, la EC2 **se apaga** pero no se borra. Al volver a iniciar el lab,
  ejecuta otra vez `bash deploy/aws/learner-lab.sh ...`: enciende la instancia y te da la nueva IP.
  Como la IP cambia, entra por SSH y ejecuta `cd ~/puno-turismo && sudo bash deploy/aws/instalar.sh`.
- Si `t3.large` no está permitido: `INSTANCE_TYPE=t3.medium bash deploy/aws/learner-lab.sh ...`
  y en `.env` usa `LIFERAY_JVM_OPTS=-Xms1g -Xmx2g`.
- Logs dentro de la EC2: `cat ~/instalacion.log`, `sudo docker compose logs -f liferay`.

## Ejecutar en tu PC (opcional, requiere Docker Desktop)

```bash
cp .env.example .env
docker compose up -d
# Sitio: http://localhost   ·   n8n: http://localhost:5678
```

## Gemini y Mercado Pago

n8n tiene 4 flujos (se importan y activan solos al arrancar):

| Flujo | Webhook | Qué hace |
|---|---|---|
| Asistente (chat + voz + Gemini) | `POST /webhook/puno-chat` | Reglas → **Gemini** con la información de Puno como contexto → respuesta. Si Gemini falla, responden las reglas |
| Pagos: crear pago | `POST /webhook/crear-pago` | Valida la reserva con el catálogo del servidor y crea la preferencia de **Mercado Pago Checkout Pro** |
| Pagos: consultar estado | `GET /webhook/estado-pago?payment_id=…` | Consulta el pago en Mercado Pago para la pantalla de confirmación |
| Pagos: notificación | `POST /webhook/mp-notificacion` | Recibe el aviso de Mercado Pago y registra el pago |

Las claves van **solo** en el `.env` del servidor (nunca en el código):

```
GEMINI_API_KEY=...        # https://aistudio.google.com/apikey
GEMINI_MODEL=gemini-3.5-flash-lite
MP_ACCESS_TOKEN=...       # Credenciales de prueba de Checkout Pro
```

Después de cambiarlas: `sudo docker compose up -d n8n`.

## Modificar el asistente, los tours o los pagos

1. Edita `n8n/catalogo-tours.json` (tours y precios), `n8n/chatbot-kb.js` (respuestas) o los `n8n/pagos-*.js`.
2. Ejecuta `python n8n/build_workflows.py`: regenera `n8n/workflows/puno-chatbot.json` y copia el catálogo a la página.
3. En el servidor: `sudo docker compose up -d --force-recreate n8n-import n8n` (y `docker compose run --rm portlet-builder` si cambió la página).

## Registro de usuarios

El portal tiene **Ingresar** y **Registrarse** (cuentas de Liferay, con CAPTCHA). Con la sesión iniciada, el menú saluda al usuario y la reserva se completa con su nombre y correo. Se activa con las variables `LIFERAY_COMPANY_PERIOD_SECURITY_PERIOD_STRANGERS*` y `LIFERAY_LOGIN_PERIOD_CREATE_PERIOD_ACCOUNT_PERIOD_ALLOW_PERIOD_CUSTOM_PERIOD_PASSWORD` de `docker-compose.yml`.

## Backup

| Script (dentro de la EC2) | Qué hace |
|---|---|
| `sudo bash deploy/aws/instalar-backup.sh` | Programa el backup diario (03:00, hora de Lima) con un temporizador de systemd |
| `sudo bash deploy/aws/backup.sh` | Copia la base de datos de Liferay (`pg_dump`), sus documentos, los datos y flujos de n8n y la configuración, y los sube a `s3://<bucket>/backups/<fecha>/` (guarda 7 copias locales y 30 en S3) |
| `sudo bash deploy/aws/restaurar.sh [fecha]` | Lista las copias o restaura una |

## Manuales (APA 7)

En la carpeta [`manuales/`](manuales/), en Word y PDF:

- **Manual de Instalación**: GitHub → AWS CLI → S3 → EC2 → IP elástica → verificación → backup.
- **Manual de Configuración**: `.env`, Liferay, registro, n8n, Gemini, Mercado Pago, catálogo, seguridad y backup.
- **Manual de Uso**: tienda, cuentas, reserva y pago, asistente Qori por texto y voz, vista móvil y administración.

Llevan la carátula institucional de la UNAJ (`manuales/caratula-unaj.docx`). Se generan con `python manuales/generar_manual.py manuales/contenido-<manual>.txt <Nombre> manuales/caratula-unaj.docx "Manual de <tipo>"` y se pasan a PDF con `manuales/convertir-pdf.ps1`.
