# Correcciones y Gaps — Documentación del Fork

> **Estado:** Documento de revisión profunda post-creación
> **Fecha:** 2026-05-02
> **Propósito:** Identificar y corregir todas las imprecisiones entre la documentación creada y el estado real del sistema

---

## §1. Hallazgos de la Revisión

### 1.1 Arquitectura Incorrecta (Documento 01)

**Problema:** El diagrama de arquitectura y la estructura de directorios son incorrectos.

**Realidad del sistema:**

```
~/.hermes/                          ← HERMES_HOME (root del proyecto)
├── SOUL.md                         ← Identidad Janitor (AGENTE)
├── config.yaml                     ← Configuración completa (no hay .env separado para config)
├── honcho.json                     ← Configuración Honcho (no Docker-compose standalone)
├── skills/                         ← ~30 categorías de skills
├── skins/                          ← Temas YAML (no TypeScript)
├── hermes-agent/                   ← CÓDIGO FUENTE de Hermes Agent
│   ├── run_agent.py
│   ├── cli.py
│   ├── model_tools.py
│   ├── toolsets.py
│   ├── agent/
│   │   ├── gateway/               ← Gateway messaging (NO REST API server)
│   │   ├── display.py             ← KawaiiSpinner, banners
│   │   ├── memory/
│   │   ├── compression/
│   │   └── ...
│   ├── hermes_cli/
│   │   ├── skin_engine.py        ← Motor de skins YAML
│   │   ├── commands.py           ← Slash command registry
│   │   ├── main.py               ← Entry point (CLI + gateway launcher)
│   │   └── ...
│   ├── gateway/
│   │   ├── run.py                ← Gateway runner (NO uvicorn/FastAPI)
│   │   ├── session.py
│   │   └── platforms/            ← Telegram, Discord, etc. adapters
│   ├── ui-tui/                   ← TUI React/Ink (separado, se запускает con --tui)
│   ├── tools/
│   │   └── registry.py
│   ├── plugins/
│   │   ├── memory/              ← Honcho, mem0, etc.
│   │   └── context_engine/
│   ├── cron/
│   ├── skills/                   ← ~95 built-in skills
│   ├── optional-skills/
│   ├── www/                      ← Dashboard
│   └── tests/
├── bin/                           ← Scripts auxiliares
├── cache/
├── sessions/                      ← Sesiones guardadas
├── memories/                      ← Memorias Honcho
├── hooks/
├── plugins/                       ← Plugins adicionales
├── scripts/
├── sandboxes/
├── logs/
├── kanban.db
├── state.db                      ← SQLite de sesiones
├── checkpoints/                  ← Snapshot system
├── image_cache/
├── audio_cache/
├── cron/output/                  ← Output de jobs cron
├── processes.json
└── gateway_state.json             ← Estado del gateway
```

**Corrección requerida:**
- Eliminar la suposición de que `hermes-fork/` es el directorio raíz del proyecto
- `hermes-fork/` es solo la carpeta de DOCUMENTACIÓN
- El código real vive en `~/.hermes/hermes-agent/`
- `~/.hermes/` es el HOME del proyecto (equivalente a `$HERMES_HOME`)

---

### 1.2 Puerto del Gateway Incorrecto (Documentos 01 y 06)

**Problema:** Se asume que el gateway corre en `http://localhost:18273` como REST API.

**Realidad:**

```
Puerto 18273: NO EXISTE en el sistema de Reck
Puerto 18273: inventado por mí en la documentación

Honcho API corre en: http://localhost:8000 (TCP en 127.0.0.1:8000)
Ollama corre en:    http://localhost:11434 (TCP en 127.0.0.1:11434)
```

El gateway de Hermes NO es un servidor HTTP REST. Es un proceso Python que:
- Se запускает via `hermes_cli/main.py gateway run`
- Se comunica con la CLI via **stdio JSON-RPC** (no HTTP)
- Los platform adapters (Telegram, Discord) usan sus propios protocolos
- La TUI Ink (`hermes --tui`) tiene su propio backend (`tui_gateway/`) que se comunica via WebSocket o stdio

**No hay endpoint `/health` público en el gateway Hermes.**

El health check correcto es:
```bash
curl http://localhost:8000/health   # Honcho API
curl http://localhost:11434/         # Ollama
```

---

### 1.3 Sistema de Skins Incorrecto (Documento 02)

**Problema:** El documento asume skins TypeScript en `ui-tui/src/skins/`.

**Realidad:**

Hay DOS sistemas de skins completamente diferentes:

#### Sistema 1: CLI Skins (activo ahora)

- **Ubicación:** `~/.hermes/skins/*.yaml` + `hermes_cli/skin_engine.py`
- **Formato:** YAML con campos: `colors`, `spinner`, `banner`, `components`
- **Motor:** Python (`skin_engine.py`) — data-driven, NO React
- **Skin activo de Reck:** `sentry-janitor`
- **Skin default:** `nous` (probable)

```yaml
# ~/.hermes/skins/sentry-janitor.yaml
name: sentry-janitor
description: "The Janitor V3.5 — Sentry Dark IDE + Cyberpunk Flamethrower"
colors:
  ui_primary: "#c2ef4e"
  ui_border: "#362d59"
  ui_text: "#e5e7eb"
  # ... más campos
spinner:
  waiting_faces: ["[▱]", "[▰]", ...]
  thinking_faces: ["(⚙)", "(!)", ...]
  thinking_verbs:
    - "incinerating garbage"
    - "auditing logic"
    - ...
```

**Instalar una skin:**
```bash
# Copiar YAML a skins/
cp my-skin.yaml ~/.hermes/skins/

# Activar en config.yaml
hermes config set display.skin sentry-janitor
```

#### Sistema 2: TUI Ink (futuro)

- **Ubicación:** `hermes-agent/ui-tui/src/skins/` (TipoScript)
- **Formato:** TypeScript exportando objetos `Skin`
- **Motor:** React + Ink
- **Activación:** `hermes --tui`

**Corrección:** Documentar AMBOS sistemas. Para el fork de Reck, el sistema activo es el de YAML skins.

---

### 1.4 Personalidades Incorrectas (Documento 03)

**Problema:** El documento asume personalidades como archivos en `~/.hermes/personalities/`.

**Realidad:**

Las personalidades están **inline en `config.yaml`** bajo `agent.personalities`:

```yaml
# ~/.hermes/config.yaml
agent:
  personalities:
    helpful: "You are a helpful, friendly AI assistant."
    concise: "You are a concise assistant. Keep responses brief..."
    kawaii: "You are a kawaii assistant! Use cute expressions like (◕‿◕✿)..."
    janitor: NO EXISTE AQUÍ
    # ... más
```

**La personalidad `janitor` viene del `SOUL.md`**, no de `config.yaml`.

**Mecanismo correcto:**
1. `SOUL.md` define la identidad base del agente (Janitor — infra/seguridad)
2. `config.yaml` define "display personalities" (kawaii, concise, technical...)
3. `display.personalty: kawaii` en config.yaml selecciona qué mostrar al usuario
4. `/personality kawaii` cambia la display personality en runtime

**Cambiar personalidad:**
```bash
# Via comando
/personality kawaii

# Via config (permanente)
/hermes config set display.personalty noir
```

---

### 1.5 Componente Tirith Faltante (Documento 01)

**Realidad:** Hermes tiene un sistema de seguridad llamado **Tirith**:

```yaml
# config.yaml
security:
  tirith_enabled: true
  tirith_path: tirith
  tirith_timeout: 5        # segundos
  tirith_fail_open: true   # si falla, permitir
```

Tirith es un scanner de seguridad para:
- Detectar secretos en archivos (API keys, passwords)
- Validar URLs y dominios
- Bloquear websites maliciosos (blocklist)

Este componente NO está documentado en ningún lado de los documentos creados.

---

### 1.6 Skill Curator Faltante (Documento 03)

**Realidad:** Hermes tiene un curator automático de skills:

```yaml
# config.yaml
curator:
  enabled: true
  interval_hours: 168      # 7 días
  min_idle_hours: 2
  stale_after_days: 30
  archive_after_days: 90
  auxiliary:
    provider: null
    model: null
```

El curator:
- Revisa skills cada 7 días
- Archiva skills no usadas en 30 días
- Elimina skills archivadas después de 90 días
- Puede usar un modelo auxiliar para clasificar skills

---

### 1.7 Checkpoint System Faltante

```yaml
# config.yaml
checkpoints:
  enabled: true
  max_snapshots: 50
  auto_prune: false
  retention_days: 7
  delete_orphans: true
  min_interval_hours: 24
```

Sistema de snapshots del estado del agente para recuperación ante crashes.

---

### 1.8 Firecrawl Web Backend (Documento 01)

```yaml
# config.yaml
web:
  backend: firecrawl
  use_gateway: false
```

Firecrawl (el stack Docker de Reck) está configurado como backend para web scraping/acceso.

---

### 1.9 MCP Servers (Documento 03 y 01)

```yaml
# config.yaml
mcp_servers:
  minimax_docs:
    url: https://platform.minimax.io/docs/mcp
    timeout: 180
    connect_timeout: 60
  minimax:
    command: uvx
    args:
      - minimax-coding-plan-mcp
      - -y
    env:
      MINIMAX_API_KEY: ${MINIMAX_API_KEY}
      MINIMAX_API_HOST: https://api.minimax.io
    timeout: 180
    connect_timeout: 60
```

Los MCP servers se configuran en `config.yaml` con `command: uvx` + args + env. Se recargan con approval.

---

### 1.10 Skills — 30+ Categorías Reales

```bash
~/.hermes/skills/
├── apple/
├── autonomous-ai-agents/
│   ├── claude-code/
│   ├── codex/
│   ├── hermes-agent/
│   └── opencode/
├── backend-code-review/
├── blog-summary/
├── code-review-quality/
├── create-implementation-plan/
├── creative/
│   ├── architecture-diagram/
│   ├── ascii-art/
│   ├── ascii-video/
│   ├── baoyu-comic/
│   ├── baoyu-infographic/
│   ├── claude-design/
│   ├── comfyui/
│   ├── excalidraw/
│   ├── humanizer/
│   ├── ideation/
│   ├── manim-video/
│   ├── p5js/
│   ├── pixel-art/
│   ├── popular-web-designs/
│   ├── pretext/
│   ├── sketch/
│   ├── songwriting-and-ai-music/
│   └── touchdesigner-mcp/
├── data-science/
│   └── jupyter-live-kernel/
├── devops/
│   ├── kanban-orchestrator/
│   ├── kanban-worker/
│   └── webhook-subscriptions/
├── diagramming/
├── dogfood/
├── domain/
├── email/
│   └── himalaya/
├── gaming/
│   ├── minecraft-modpack-server/
│   └── pokemon-player/
├── gifs/
│   └── gif-search/
├── github/
│   ├── codebase-inspection/
│   ├── github-auth/
│   ├── github-code-review/
│   ├── github-issues/
│   ├── github-pr-workflow/
│   └── github-repo-management/
├── inference-sh/
├── mcp/
│   └── native-mcp/
├── media/
│   ├── heartmula/
│   ├── songsee/
│   ├── spotify/
│   └── youtube-content/
├── mlops/
│   ├── evaluation/
│   │   ├── evaluating-llms-harness/
│   │   └── weights-and-biases/
│   ├── inference/
│   │   ├── llama-cpp/
│   │   ├── obliteratus/
│   │   ├── outlines/
│   │   └── serving-llms-vllm/
│   ├── models/
│   │   ├── audiocraft-audio-generation/
│   │   └── segment-anything-model/
│   ├── research/
│   │   └── dspy/
│   └── training/
│       ├── axolotl/
│       ├── fine-tuning-with-trl/
│       └── unsloth/
├── note-taking/
│   └── obsidian/
├── productivity/
│   ├── airtable/
│   ├── google-workspace/
│   ├── linear/
│   ├── maps/
│   ├── nano-pdf/
│   ├── notion/
│   ├── ocr-and-documents/
│   └── powerpoint/
├── red-teaming/
│   └── godmode/
├── research/
│   ├── arxiv/
│   ├── blogwatcher/
│   ├── llm-wiki/
│   └── polymarket/
├── skill-guardian/
├── smart-home/
│   └── openhue/
├── social-media/
│   └── xurl/
├── software-development/
│   ├── debugging-hermes-tui-commands/
│   ├── hermes-agent-skill-authoring/
│   ├── node-inspect-debugger/
│   ├── plan/
│   ├── python-debugpy/
│   ├── requesting-code-review/
│   ├── spike/
│   ├── subagent-driven-development/
│   ├── systematic-debugging/
│   └── test-driven-development/
└── yuanbao/
    └── yuanbao/
```

Total real: **~95 skills** organizadas en **30+ categorías**.

---

### 1.11 OpenCode vs Claude Code

**Realidad actual (2026-05-02):**
- **OpenCode** instalado: `/home/reck/.nvm/versions/node/v24.14.1/bin/opencode`
- **Claude Code** NO instalado (la npm package no funciona con MiniMax)
- OpenCode es el coding agent primario del fork

El documento 03 menciona Claude Code pero no OpenCode como alternativa.

---

### 1.12 Honcho — Arquitectura Real

**Realidad:**

```
Honcho es UN stack separado que Hermes consume como plugin de memoria.

~/.hermes/honcho.json    ← Config del workspace
~/.hermes/honcho/         ← NO EXISTE (Honcho corre en Docker, no local)

Docker de Honcho (firecrawl stack):
├── honcho-api        → http://localhost:8000
├── deriver           → Background worker (consume de RabbitMQ)
├── db (PostgreSQL)   → 127.0.0.1:5432
├── redis             → 127.0.0.1:6379
└── rabbitmq         → 127.0.0.1:5672
```

**Honcho internally llama a MiniMax para:**
- Dialectic chat (chat con contexto)
- Deriver (formación de memoria)
- Summary (resúmenes de sesión)
- Dreamer (consolidación de memoria)

**El endpoint `/v1/summarizer` que devolvía 404** — Honcho NO tiene ese endpoint. El summarizer se hace internamente en el deriver, no via HTTP.

---

## §2. Resumen de Correcciones Necesarias

| Documento | Problema | Severidad |
|---|---|---|
| 01-ARQUITECTURA | Estructura de directorios completamente incorrecta | 🔴 Crítica |
| 01-ARQUITECTURA | Puerto gateway 18273 no existe | 🔴 Crítica |
| 01-ARQUITECTURA | Missing: Tirith, Curator, Checkpoints, Firecrawl, MCP | 🟡 Media |
| 02-DISEÑO-TUI | Sistema de skins TypeScript no es el activo | 🔴 Crítica |
| 03-PERSONALIDADES | Personalidades inline en config.yaml, no archivos | 🔴 Crítica |
| 03-PERSONALIDADES | Skills: 30+ categorías reales, no solo 16 | 🟡 Media |
| 05-GUIA-INSTALACION | Puerta gateway incorrecta | 🟡 Media |
| 06-ENDPOINTS-API | Gateway no es REST API en puerto 18273 | 🔴 Crítica |
| README | Menciona puerto 18273 | 🟡 Media |

---

## §3. Arquitectura Real Correcta

```
┌─────────────────────────────────────────────────────────────┐
│                    USUARIO (Reck)                           │
│         CLI (WSL2) · Telegram · TUI Ink (future)          │
└────────────────────────────┬────────────────────────────────┘
                             │ stdio / Telegram API / WebSocket
┌────────────────────────────▼────────────────────────────────┐
│            HERMES CLI + GATEWAY (mismo proceso)            │
│                                                             │
│  hermes_cli/main.py ──── gateway/run.py ──── platforms/   │
│  • CLI prompts          • Session management    • Telegram  │
│  • Slash commands       • Platform adapters     • Discord  │
│  • Skin engine          • Tool orchestration    • ...      │
│  • Skill loader                                                      │
└────────────────────────────┬────────────────────────────────┘
                             │
                             │ (para memoria y context)
                             ▼
┌─────────────────────────────────────────────────────────────┐
│              HONCHO STACK (Docker firecrawl)                │
│                                                             │
│  honcho-api  ──► PostgreSQL + pgvector  (memoria)          │
│  deriver     ──► RabbitMQ + Redis                          │
│  Dreamer     ──► MiniMax-M2.7 ( reasoning)                 │
│                                                             │
│  Puerto: 8000 (API REST)                                   │
└─────────────────────────────────────────────────────────────┘
                             │
                             │ (para inference auxiliar)
                             ▼
                  ┌─────────────────────┐
                  │     OLLAMA LOCAL    │
                  │   gemma4:e2b       │
                  │  localhost:11434   │
                  └─────────────────────┘
                             │
                             │ (para LLM principal)
                             ▼
                  ┌─────────────────────┐
                  │   MINIMAX API       │
                  │  MiniMax-M2.7      │
                  │  api.minimax.io    │
                  └─────────────────────┘
```

---

## §4. Corrección: Puertos Reales

| Servicio | Puerto | URL |
|---|---|---|
| Honcho API | 8000 | http://127.0.0.1:8000 |
| Honcho WebSocket | 8000 | ws://127.0.0.1:8000 |
| Ollama | 11434 | http://localhost:11434 |
| Ollama OpenAI compat | 11434 | http://localhost:11434/v1 |
| PostgreSQL | 5432 | postgresql://honcho:honcho@127.0.0.1 |
| Redis | 6379 | redis://localhost |
| RabbitMQ | 5672 | amqp://guest:guest@localhost |
| Firecrawl API | 3002 | http://localhost:3002 |
| **Hermes Gateway** | **N/A** | **stdio JSON-RPC, no HTTP** |
