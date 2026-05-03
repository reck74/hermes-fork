# Endpoints API — Hermes Fork

> ⚠️ **CORRECCIÓN CRÍTICA (2026-05-02):** El documento original asumía que Hermes Gateway es un servidor REST API en puerto 18273. ESTO ES INCORRECTO. El gateway es un proceso Python que se comunica via **stdio JSON-RPC** con la CLI, NO via HTTP. Ver `07-CORRECCIONES-Y-GAPS.md` §1.2 y §1.8 para detalles.

> **Para el agente desarrollador:** este documento documenta los endpoints reales disponibles: la API de Honcho (puerto 8000) y los protocolos internos de Hermes. El gateway Hermes NO expone endpoints HTTP REST públicos.

---

## §1. Arquitectura de Comunicación Real

### 1.1 El Gateway NO es un Servidor HTTP

```
❌ INCORRECTO (lo que el doc original asumía):
  Cliente HTTP → GET /health → :18273 → Gateway FastAPI

✅ CORRECTO (realidad del sistema):
  CLI (Hermes) ←──── stdio JSON-RPC ────→ Gateway (mismo proceso)
  Telegram Bot ←─── Telegram Bot API ──→ Platform adapters
  Discord Bot  ←─── Discord WebSocket ──→ Platform adapters
```

**El gateway Hermes NO tiene:**
- Puerto HTTP propio (no existe `:18273`)
- Endpoint `/health`
- Endpoint `/v1/chat`
- Endpoint `/v1/sessions`
- WebSocket para clientes HTTP externos

### 1.2 Servicios HTTP Reales en el Sistema

| Servicio | Puerto | Tipo | Endpoint real |
|---|---|---|---|
| **Honcho API** | 8000 | REST + WebSocket | `http://127.0.0.1:8000` |
| Ollama | 11434 | REST (OpenAI compat) | `http://localhost:11434/v1` |
| Firecrawl | 3002 | REST | `http://localhost:3002` |
| PostgreSQL | 5432 | TCP | `postgresql://honcho:honcho@127.0.0.1` |
| Redis | 6379 | TCP | `redis://localhost` |

---

## §2. Honcho API — Endpoints Reales

> La única API HTTP real expuesta por el stack Hermes/Honcho es la **Honcho API** en puerto 8000.

### 2.1 Base URL

```
Honcho API:  http://127.0.0.1:8000
WebSocket:   ws://127.0.0.1:8000
```

### 2.2 Autenticación

```bash
# Header (recomendado)
Authorization: Bearer <api_key>

# Via query param (solo desarrollo)
?api_key=<api_key>
```

### 2.3 Endpoints Honcho v1

#### GET /health

```bash
curl http://127.0.0.1:8000/health
```

**Response 200:**
```json
{
  "status": "healthy",
  "version": "0.1.0",
  "uptime": 3600.5
}
```

#### POST /v1/peers/{peer_id}/chat

Envía un mensaje a un peer (usuario o agente).

```bash
curl -X POST http://127.0.0.1:8000/v1/peers/{peer_id}/chat \
  -H "Authorization: Bearer {api_key}" \
  -H "Content-Type: application/json" \
  -d '{
    "message": "qué hemos trabajado recientemente?",
    "agentic": true,
    "context": {}
  }'
```

**Parámetros:**
- `peer_id` — ID del peer (ej: `reck`, `hermes`)
- `message` — mensaje del usuario
- `agentic` — si `true`, usa el agente Dialectic para responder con contexto
- `context` — contexto adicional (opcional)

**Response 200:**
```json
{
  "response": "Hemos trabajado en el fork de Hermes, configurando...",
  "peer_id": "reck",
  "message_id": "msg_abc123",
  "context": {
    "recent_topics": ["hermes-fork", "git-sync"],
    "conclusions": ["Reck prefiere respuestas concisas"]
  }
}
```

#### GET /v1/peers/{peer_id}/memory

Obtiene la memoria de un peer.

```bash
curl http://127.0.0.1:8000/v1/peers/{peer_id}/memory \
  -H "Authorization: Bearer {api_key}"
```

**Response 200:**
```json
{
  "peer_id": "reck",
  "observations": [
    {
      "id": "obs_001",
      "content": "Reck prefiere respuestas concisas",
      "created_at": "2026-05-01T10:00:00Z"
    }
  ],
  "conclusions": [
    {
      "id": "conc_001",
      "content": "Reck trabaja en WSL2 Ubuntu 24.04",
      "created_at": "2026-05-01T09:00:00Z"
    }
  ]
}
```

#### GET /v1/peers/{peer_id}/history

Obtiene el historial de mensajes de un peer.

```bash
curl "http://127.0.0.1:8000/v1/peers/{peer_id}/history?limit=50" \
  -H "Authorization: Bearer {api_key}"
```

**Query params:**
- `limit` — máximo de mensajes (default: 50)
- `offset` — offset para paginación
- `session_id` — filtrar por sesión específica

**Response 200:**
```json
{
  "peer_id": "reck",
  "messages": [
    {
      "id": "msg_001",
      "role": "user",
      "content": "Hola Janitor",
      "created_at": "2026-05-01T10:00:00Z"
    },
    {
      "id": "msg_002",
      "role": "assistant",
      "content": "Dime en qué puedo ayudarte.",
      "created_at": "2026-05-01T10:00:05Z"
    }
  ],
  "total": 2,
  "has_more": false
}
```

#### GET /v1/search

Búsqueda vectorial en memoria.

```bash
curl -X POST http://127.0.0.1:8000/v1/search \
  -H "Authorization: Bearer {api_key}" \
  -H "Content-Type: application/json" \
  -d '{
    "query": "proyectos de coding recientes",
    "peer_id": "reck",
    "limit": 10
  }'
```

**Response 200:**
```json
{
  "query": "proyectos de coding recientes",
  "results": [
    {
      "content": "Fork de Hermes Agent configurado",
      "score": 0.92,
      "peer_id": "reck",
      "created_at": "2026-05-01T10:00:00Z"
    }
  ]
}
```

#### POST /v1/conclusions

Crea una conclusión persistente sobre un peer.

```bash
curl -X POST http://127.0.0.1:8000/v1/conclusions \
  -H "Authorization: Bearer {api_key}" \
  -H "Content-Type: application/json" \
  -d '{
    "peer_id": "reck",
    "conclusion": "Reck prefiere respuestas visuales con dashboards"
  }'
```

### 2.4 WebSocket — Honcho

```javascript
// Conexión WebSocket a Honcho
const ws = new WebSocket('ws://127.0.0.1:8000/ws');

// Suscribirse a actualizaciones de un peer
ws.send(JSON.stringify({
  action: 'subscribe',
  peer_id: 'reck'
}));

// Recibir mensajes en tiempo real
ws.onmessage = (event) => {
  const data = JSON.parse(event.data);
  console.log('Nueva observación:', data);
};
```

### 2.5 Códigos de Error Honcho

| Código | Significado |
|---|---|
| 400 | Bad request — parámetros inválidos |
| 401 | Unauthorized — API key inválida |
| 404 | Peer no encontrado |
| 429 | Rate limit excedido |
| 500 | Error interno del servidor |
| 503 | Honcho no disponible (Docker down) |

### 2.6 Rate Limits

| Endpoint | Límite | Ventana |
|---|---|---|
| `/v1/chat` | 60 requests | por minuto |
| `/v1/search` | 30 requests | por minuto |
| `/health` | 120 requests | por minuto |
| Otros | 100 requests | por minuto |

---

## §3. Ollama API (OpenAI Compatible)

Ollama expone una API OpenAI-compatible en `localhost:11434/v1`.

### 3.1 Chat Completions

```bash
curl http://localhost:11434/v1/chat/completions \
  -H "Content-Type: application/json" \
  -d '{
    "model": "gemma4:e2b",
    "messages": [
      {"role": "user", "content": "Genera un título para esta sesión"}
    ],
    "temperature": 0.7
  }'
```

### 3.2 Embeddings

```bash
curl http://localhost:11434/v1/embeddings \
  -H "Content-Type: application/json" \
  -d '{
    "model": "gemma4:e2b",
    "input": "texto a embeber"
  }'
```

### 3.3 Modelos Disponibles en Ollama

| Modelo | Uso | Tamaño |
|---|---|---|
| `gemma4:e2b` | Título de sesión, embeddings | ~2B params |
| `moondream2` | VLM (vision) | ~1B params |
| `nomic-embed-text` | Embeddings (alternativa) | ~137M params |

---

## §4. Firecrawl API

El backend de web scraping está en `localhost:3002`.

### 4.1 Health

```bash
curl http://localhost:3002/health
```

### 4.2 Scraper un sitio

```bash
curl -X POST http://localhost:3002/scrape \
  -H "Content-Type: application/json" \
  -d '{
    "url": "https://example.com",
    "formats": ["markdown", "html"]
  }'
```

---

## §5. Lo que NO Existe

Esta sección documenta los endpoints que el documento original inventaba y que **NO existen** en el sistema real:

| Endpoint inventado | Razón | Alternativa real |
|---|---|---|
| `GET /health` en `:18273` | Gateway Hermes no es HTTP | `curl http://localhost:8000/health` (Honcho) |
| `POST /v1/chat` en gateway | Gateway usa stdio, no HTTP | Honcho API `/v1/peers/{peer_id}/chat` |
| `GET /v1/sessions` | No existe endpoint de sesiones | Buscar en `~/.hermes/state.db` |
| `WS /gateway/ws` | No existe WebSocket gateway | La TUI Ink tiene su propio sistema |
| `GET /v1/summarizer` | Honcho no tiene este endpoint | Summarización interna en deriver |
