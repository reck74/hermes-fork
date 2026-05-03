# Componentes Descubiertos — Segunda Revisión

> **Fecha:** 2026-05-02 (segunda pasada)
> **Estado:** Complemento a `07-CORRECCIONES-Y-GAPS.md`

---

## §1. API Server Platform Adapter — COMPONENTE CRÍTICO FALTANTE

> ⚠️ **Este es el endpoint HTTP que faltaba en la documentación.** NO es el gateway Hermes (que sigue siendo stdio JSON-RPC), pero Hermes SÍ incluye un platform adapter que expone un servidor HTTP OpenAI-compatible.

### 1.1 Puerto y Endpoints

**Puerto por defecto:** `8642` (configurable via `API_SERVER_PORT` o `platforms.api_server.port`)

### 1.2 Endpoints Disponibles

| Método | Path | Descripción |
|---|---|---|
| `POST` | `/v1/chat/completions` | OpenAI Chat Completions (stateless, opcional session continuity via `X-Hermes-Session-Id`) |
| `POST` | `/v1/responses` | OpenAI Responses API (stateful via `previous_response_id`) |
| `GET` | `/v1/responses/{response_id}` | Recuperar respuesta almacenada |
| `DELETE` | `/v1/responses/{response_id}` | Eliminar respuesta almacenada |
| `GET` | `/v1/models` | Lista `hermes-agent` como modelo disponible |
| `GET` | `/v1/capabilities` | Capacidades de la API en formato machine-readable |
| `POST` | `/v1/runs` | Inicia un run, devuelve `run_id` inmediatamente (202) |
| `GET` | `/v1/runs/{run_id}` | Estado actual del run |
| `GET` | `/v1/runs/{run_id}/events` | Stream SSE de eventos del lifecycle |
| `POST` | `/v1/runs/{run_id}/stop` | Interrumpe un agent en ejecución |
| `GET` | `/health` | Health check básico |
| `GET` | `/health/detailed` | Status rico para dashboards |

### 1.3 Compatibilidad con Frontends

Este adapter permite conectar cualquier frontend OpenAI-compatible:
- **Open WebUI**
- **LobeChat**
- **LibreChat**
- **AnythingLLM**
- **NextChat**
- **ChatBox**

```bash
# Conexión desde Open WebUI
URL: http://localhost:8642/v1
API Key: (cualquier valor, no requerido en modo desarrollo)
```

### 1.4 Habilitar API Server

```yaml
# ~/.hermes/config.yaml
platforms:
  api_server:
    enabled: true
    port: 8642
    host: 127.0.0.1
    # Opcional: require API key
    # api_key: your-secret-key
```

### 1.5 Runs y Eventos

El sistema de `runs` es un patrón de ejecución asíncrona:
1. `POST /v1/runs` → devuelve `run_id` inmediatamente (202 Accepted)
2. `GET /v1/runs/{run_id}/events` → stream SSE con eventos:
   - `run.created`
   - `run.started`
   - `agent.thinking`
   - `agent.responding`
   - `tool.calls`
   - `run.completed`
   - `run.stopped`
   - `run.error`

### 1.6 Ubicación en el Código

```
~/.hermes/hermes-agent/gateway/platforms/api_server.py  (2903 líneas)
```

---

## §2. TUI Gateway — WebSocket Transport

### 2.1 Arquitectura

El directorio `tui_gateway/` NO es el TUI Ink de React. Es un servidor JSON-RPC que soporta DOS transports:

```
┌─────────────────────────────────────────────────┐
│              TUI Gateway Server                  │
│                                               │
│  tui_gateway/server.py                         │
│  ├── StdioTransport  ← Modo CLI estándar        │
│  └── WSTransport    ← Modo WebSocket          │
│                                               │
│  Mismo dispatch para ambos:                    │
│  • RPC methods                                │
│  • Slash commands                             │
│  • Approval/clarify/sudo flows                │
│  • Agent events                               │
└─────────────────────────────────────────────────┘
```

### 2.2 Montaje WebSocket en FastAPI

```python
# ejemplo de integración
from fastapi import WebSocket
from tui_gateway.ws import handle_ws

@app.websocket("/api/ws")
async def ws(ws: WebSocket):
    await handle_ws(ws)
```

### 2.3 Wire Protocol

**Identico a stdio:** newline-delimited JSON-RPC en ambas direcciones.
- Server emite `gateway.ready` al conectar
- Echo de responses/events para requests inbound

### 2.4 Crash Forensics

`tui_gateway/server.py` incluye un panic hook que loguea excepciones no-handled a:
```
~/.hermes/logs/tui_gateway_crash.log
```

### 2.5 Ubicación en el Código

```
~/.hermes/hermes-agent/tui_gateway/
├── __init__.py
├── entry.py
├── event_publisher.py
├── render.py
├── server.py         ← Dispatch principal (StdioTransport)
├── slash_worker.py
├── transport.py      ← StdioTransport, WSTransport
└── ws.py            ← WSTransport (FastAPI WebSocket)
```

---

## §3. Web Dashboard — React/Vite Frontend

### 3.1 Stack

```
~/.hermes/hermes-agent/web/     ← Frontend React
├── src/
│   ├── App.tsx
│   ├── components/
│   ├── pages/
│   ├── hooks/
│   └── ...
├── package.json
├── vite.config.ts
└── public/
```

### 3.2 Relación con TUI Gateway

El web dashboard se conecta al TUI Gateway via WebSocket (`/api/ws`).

---

## §4. Documentation Website — Docusaurus

### 4.1 Stack

```
~/.hermes/hermes-agent/website/  ← Documentación Docusaurus
├── docs/
│   ├── developer-guide/
│   ├── getting-started/
│   ├── guides/
│   ├── integrations/
│   ├── reference/
│   └── user-guide/
├── docusaurus.config.ts
└── src/
```

### 4.2 Contenido

Documentación oficial del proyecto con guías de:
- Developer guide
- Getting started
- Integrations (Telegram, Discord, Slack, etc.)
- Reference (API, configuration)
- User guide

---

## §5. Plugins System

### 5.1 Ubicación

```
~/.hermes/hermes-agent/plugins/
├── __init__.py
├── context_engine/
├── disk-cleanup/
├── example-dashboard/
├── google_meet/
├── hermes-achievements/
├── image_gen/
├── kanban/
├── memory/
│   ├── __init__.py
│   ├── honcho.py        ← Plugin de memoria Honcho
│   ├── mem0.py
│   └── ...
├── observability/
├── platforms/
│   ├── __init__.py
│   ├── telegram.py
│   ├── discord.py
│   └── ...
├── spotify/
└── strike-freedom-cockpit/
```

### 5.2 Plugins Installable

```bash
hermes plugins install spotify
hermes plugins install kanban
hermes plugins list
hermes plugins uninstall <name>
```

### 5.3 Spotify Plugin

El plugin `spotify/` permite control de playback via el agente.

### 5.4 Kanban Plugin

Plugin de gestión de tareas/kanban integrado con Hermes.

---

## §6. Optional Skills — 17 Categorías Adicionales

### 6.1 Categorías

```
~/.hermes/hermes-agent/optional-skills/
├── DESCRIPTION.md
├── autonomous-ai-agents/
├── blockchain/
├── communication/
├── creative/
├── devops/
├── dogfood/
├── email/
├── health/
├── mcp/
├── migration/
├── mlops/
├── productivity/
├── research/
├── security/
└── web-development/
```

**Total de skills opcionales: ~50+ skills** en estas categorías.

### 6.2 Instalación

```bash
# Instalar categoría completa
hermes skills install optional.security

# Ver categorías disponibles
hermes skills list --optional
```

---

## §7. Release Notes — Historial de Versiones

### 7.1 Versiones Disponibles

```
~/.hermes/hermes-agent/
├── RELEASE_v0.2.0.md
├── RELEASE_v0.3.0.md
├── RELEASE_v0.4.0.md
├── RELEASE_v0.5.0.md
├── RELEASE_v0.6.0.md
├── RELEASE_v0.7.0.md
├── RELEASE_v0.8.0.md
├── RELEASE_v0.9.0.md
├── RELEASE_v0.10.0.md
├── RELEASE_v0.11.0.md
└── RELEASE_v0.12.0.md
```

### 7.2 Changelog Recomendado

Para el fork, es importante revisar estas notas para:
- Nuevas features que podrían necesitar merge
- Breaking changes que afecten compatibilidad
- Deprecations a evitar

---

## §8. Shell Hooks

```python
# ~/.hermes/hermes-agent/agent/shell_hooks.py

# Permite injectar comandos en el shell antes/después de ejecuciones
# Útil para:
# - Auto-activar venvs
# - Configurar prompt personalizado
# - Integración con direnv
```

---

## §9. ACP Protocol — Protocolo de Comunicación Entre Agentes

### 9.1 Componentes

```
~/.hermes/hermes-agent/
├── acp_adapter/        ← Adapter para protocolo ACP
├── acp_registry/       ← Registro de capacidades ACP
└── tinker-atropos/    ← Agente externo que usa ACP
```

### 9.2 ACP (Agent Communication Protocol)

Protocolo para comunicación entre múltiples agentes Hermes o entre Hermes y otros sistemas.

---

## §10. Model Adapters — Múltiples Proveedores LLM

### 10.1 Adapters Disponibles

```
~/.hermes/hermes-agent/agent/
├── anthropic_adapter.py      ← Anthropic (Claude)
├── bedrock_adapter.py        ← AWS Bedrock
├── codex_responses_adapter.py ← OpenAI Codex
├── gemini_cloudcode_adapter.py
├── gemini_native_adapter.py
├── google_code_assist.py
├── moonshot_schema.py
├── lmstudio_reasoning.py
└── ... (más adapters)
```

### 10.2 Provider Configuration

```yaml
# ~/.hermes/config.yaml
providers:
  anthropic:
    model: claude-sonnet-4-7
    api_key: sk-ant-...
  
  openai:
    model: gpt-4o
    api_key: sk-proj-...
  
  gemini:
    model: gemini-2.0-flash-exp
    api_key: ...
  
  ollama:
    model: gemma4:e2b
    base_url: http://localhost:11434/v1
```

---

## §11. Environments — Configuraciones por Entorno

```
~/.hermes/hermes-agent/environments/
```

Directorio con configuraciones pre-hechas para diferentes entornos de deployment.

---

## §12. Flake.nix — NixOS Support

```
~/.hermes/hermes-agent/flake.nix
~/.hermes/hermes-agent/flake.lock
```

Soporte para Nix/NixOS deployment.

---

## §13. Revisión de Puertos — Estado Final

| Servicio | Puerto | Tipo | ¿Existe? |
|---|---|---|---|
| Honcho API | 8000 | HTTP REST | ✅ Real |
| Ollama | 11434 | HTTP REST (OpenAI compat) | ✅ Real |
| Firecrawl API | 3002 | HTTP REST | ✅ Real |
| Hermes API Server | **8642** | HTTP REST (OpenAI compat) | ✅ Descubierto ahora |
| Hermes Gateway | N/A | stdio JSON-RPC | ✅ Real (no HTTP) |
| TUI Gateway WS | configurable | WebSocket | ✅ Descubierto ahora |
| PostgreSQL (Honcho) | 5432 | TCP | ✅ En Docker |
| Redis (Honcho) | 6379 | TCP | ✅ En Docker |
| RabbitMQ | 5672 | AMQP | ✅ En Docker |
| **Puerto 18273** | — | — | ❌ **INVENTADO por mí** |

---

## §14. Resumen de Updates a Documentos

| Documento | Contenido a Agregar |
|---|---|
| `01-ARQUITECTURA-TECNICA.md` | API Server Platform (puerto 8642), TUI Gateway WebSocket, plugins system, optional skills, release notes |
| `06-ENDPOINTS-API.md` | Agregar sección de API Server (puerto 8642) — es el endpoint HTTP real del gateway Hermes |
| `01-ARQUITECTURA` | Diagramas de TUI Gateway (Stdio + WS dual transport) |
| `README.md` | Mentionar API Server como forma de conectar frontends externos |
