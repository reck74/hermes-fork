# Arquitectura Técnica — Hermes Fork

> **Para el agente desarrollador:** este documento describe la arquitectura técnica completa del fork. Toda decisión de implementación debe alinearse con esta estructura.

---

## §1. Vista General del Sistema

> ⚠️ **CORRECCIÓN IMPORTANTE:** La estructura de este documento fue actualizada el 2026-05-02 tras una revisión profunda del sistema real de Reck. Los errores principales eran: puerto del gateway incorrecto, estructura de directorios inventada, y componentes faltantes. Ver `07-CORRECCIONES-Y-GAPS.md` para detalle completo.

```
┌──────────────────────────────────────────────────────────────────────┐
│                         USUARIO (Reck)                                │
│              CLI WSL2 · Telegram · TUI Ink (futuro)                   │
└─────────────────────────────┬──────────────────────────────────────────┘
                              │ stdio JSON-RPC / Telegram Bot API
┌─────────────────────────────▼──────────────────────────────────────────┐
│                    HERMES CLI + GATEWAY (mismo proceso)                │
│                                                                        │
│  hermes_cli/main.py ──────► gateway/run.py ──────► platforms/         │
│  • CLI prompts              • Session management        • Telegram     │
│  • Slash commands           • Platform adapters         • Discord      │
│  • Skin engine (YAML)      • Tool orchestration        • ...          │
│  • Skill loader                                                           │
└─────────────────────────────┬──────────────────────────────────────────┘
                              │
                              │ (memoria + context + Dialectic API)
                              ▼
┌──────────────────────────────────────────────────────────────────────────┐
│                      HONCHO STACK (Docker firecrawl)                    │
│                                                                          │
│  honcho-api ──► PostgreSQL + pgvector  (memoria vectorial)             │
│  deriver    ──► RabbitMQ + Redis                                       │
│  Dreamer    ──► MiniMax-M2.7 (reasoning)                               │
│                                                                          │
│  Puerto: 8000 (API REST)                                               │
└──────────────────────────────────────────────────────────────────────────┘
                              │
                              │ (inference auxiliar)
                              ▼
┌──────────────────────────────────┐
│          OLLAMA LOCAL            │
│  gemma4:e2b  ·  localhost:11434 │
│  • Title generation              │
└──────────────────────────────────┘
                              │
                              │ (LLM principal)
                              ▼
┌──────────────────────────────────┐
│         MINIMAX API              │
│  MiniMax-M2.7 · api.minimax.io  │
└──────────────────────────────────┘
```

### Stack Tecnológico Real

| Componente | Tecnología | Ubicación/Docker |
|---|---|---|
| Hermes CLI + Gateway | Python | `~/.hermes/hermes-agent/` |
| Gateway | stdio JSON-RPC (NO FastAPI/HTTP) | Mismo proceso que CLI |
| Skin engine | Python YAML-driven | `hermes_cli/skin_engine.py` |
| TUI (futuro) | React + Ink | `hermes-agent/ui-tui/` |
| Mensajería | stdio + platform adapters | `gateway/platforms/` |
| Base de datos | PostgreSQL + pgvector | Docker firecrawl, puerto 5432 |
| Cache | Redis | Docker firecrawl, puerto 6379 |
| Cola | RabbitMQ | Docker firecrawl, puerto 5672 |
| LLM principal | MiniMax-M2.7 | api.minimax.io (Anthropic-compatible) |
| LLM auxiliar | Ollama + gemma4:e2b | localhost:11434 |
| Embeddings | OpenAI text-embedding-3-small | via OpenAI API |
| Web backend | Firecrawl | Docker firecrawl, puerto 3002 |
| Seguridad | Tirith scanner | `security.tirith_*` en config |
| Skills curator | Auto-curator | `curator.*` en config |
| Checkpoints | SQLite snapshots | `checkpoints.*` en config |

### Puertos y Endpoints Reales

| Servicio | Puerto | URL |
|---|---|---|
| Honcho API | 8000 | http://127.0.0.1:8000 |
| Honcho WebSocket | 8000 | ws://127.0.0.1:8000 |
| Ollama | 11434 | http://localhost:11434 |
| Ollama OpenAI compat | 11434 | http://localhost:11434/v1 |
| RabbitMQ | 5672 | amqp://guest:guest@localhost |
| PostgreSQL | 5432 | postgresql://honcho:honcho@127.0.0.1 |
| Redis | 6379 | redis://localhost |
| Firecrawl API | 3002 | http://localhost:3002 |
| Hermes Gateway | **N/A** | **stdio JSON-RPC, NO HTTP** |

---

## §2. Estructura de Directorios del Proyecto

> **NOTA:** `hermes-fork/` en el escritorio de Reck es SOLO la carpeta de **documentación**. El código real de Hermes Agent vive en `~/.hermes/hermes-agent/` y `~/.hermes/` es el `$HERMES_HOME` (home del proyecto).

```
~/.hermes/                              ← HERMES_HOME (root del proyecto)
├── SOUL.md                             ← Identidad del agente (Janitor)
├── config.yaml                         ← Configuración completa
├── honcho.json                         ← Config de workspace Honcho
├── state.db                            ← SQLite de sesiones (FTS5)
├── gateway_state.json                  ← Estado del gateway
├── gateway.pid / gateway.lock          ← PID y lock del gateway
│
├── hermes-agent/                       ← CÓDIGO FUENTE de Hermes Agent
│   ├── run_agent.py                    ← AIAgent class (entry point)
│   ├── cli.py                          ← HermesCLI (CLI principal)
│   ├── model_tools.py                  ← Tool orchestration
│   ├── toolsets.py                     ← Toolset definitions
│   ├── hermes_state.py                 ← SessionDB (SQLite sessions)
│   ├── hermes_constants.py             ← get_hermes_home(), paths
│   │
│   ├── agent/                         ← Agent internals
│   │   ├── display.py                 ← KawaiiSpinner, banners
│   │   ├── memory/                    ← Memory providers (honcho, mem0)
│   │   ├── compression/               ← Context compression
│   │   └── ...
│   │
│   ├── hermes_cli/                    ← CLI infrastructure
│   │   ├── skin_engine.py            ← Motor de skins YAML
│   │   ├── commands.py               ← Slash command registry
│   │   ├── main.py                   ← Entry point CLI + gateway launcher
│   │   └── ...
│   │
│   ├── gateway/                      ← Messaging gateway
│   │   ├── run.py                   ← GatewayRunner (NO es servidor HTTP)
│   │   ├── session.py               ← Session management
│   │   ├── platforms/               ← Platform adapters
│   │   │   ├── telegram.py
│   │   │   ├── discord.py
│   │   │   └── ... (20+ adapters)
│   │   └── builtin_hooks/
│   │
│   ├── ui-tui/                       ← TUI React/Ink (opcional, con --tui)
│   │   ├── src/
│   │   │   ├── components/
│   │   │   ├── skins/              ← TypeScript skins (futuro)
│   │   │   └── ...
│   │   └── package.json
│   │
│   ├── tools/                        ← Tool implementations
│   │   └── registry.py
│   │
│   ├── plugins/                      ← Plugin system
│   │   ├── memory/                  ← honcho, mem0, etc.
│   │   ├── context_engine/
│   │   └── ...
│   │
│   ├── skills/                       ← ~95 built-in skills
│   ├── optional-skills/
│   ├── cron/                         ← Scheduler
│   ├── www/                          ← Dashboard
│   ├── tests/
│   └── scripts/
│
├── skills/                             ← Skills instaladas por usuario (~30 cats)
├── skins/                              ← CLI skins (YAML, activo ahora)
│   ├── sentry-janitor.yaml           ← Skin de Janitor (activo)
│   ├── nous.yaml
│   └── ... (15+ skins)
│
├── sessions/                           ← Sesiones guardadas
├── memories/                           ← Memorias de Honcho
├── checkpoints/                        ← Snapshots de estado
├── cron/output/                        ← Output de jobs cron
├── cache/
├── image_cache/
├── audio_cache/
├── logs/
│   ├── agent.log
│   ├── errors.log
│   └── gateway.log
├── sandboxes/                          ← Sandboxes de código
├── hooks/
├── plugins/
├── bin/
├── kanban.db
├── processes.json
├── auth.json / auth.lock
├── pairing/
├── pastes/
├── model_dev_cache.json
└── ... (más archivos de estado)
```

---

## §3. Gateway — Comunicación stdio JSON-RPC

> ⚠️ El gateway de Hermes NO es un servidor FastAPI/HTTP. Es un proceso Python que se comunica via **stdio JSON-RPC** con la CLI, y via los protocolos nativos de cada plataforma (Telegram Bot API, Discord WebSocket, etc.).

### 3.1 El Gateway NO es un REST API Server

```
┌─────────────┐     stdio JSON-RPC      ┌──────────────────────┐
│   CLI       │ ◄──────────────────────► │  HERMES GATEWAY      │
│  (Hermes)   │                         │                      │
└─────────────┘                         │  gateway/run.py       │
                                        │  • Session manager    │
                                        │  • Platform adapters  │
┌─────────────┐     Telegram Bot API    │  • Tool orchestration│
│  Telegram   │ ◄──────────────────────► │                      │
└─────────────┘                         └──────────────────────┘
                                                 │
                                        ┌────────┴─────────┐
                                        ▼                  ▼
                                   ┌────────┐         ┌────────┐
                                   │Telegram│         │Discord │
                                   │Adapter │         │Adapter │
                                   └────────┘         └────────┘
```

**Lo que el gateway SÍ hace:**
- Gestiona sesiones entre CLI y plataformas
- Routea mensajes entre usuarios y el agente
- Se comunica con cada platform via su protocolo nativo
- Lanza approval requests para comandos peligrosos

**Lo que el gateway NO hace:**
- No expone endpoints HTTP REST
- No tiene `/v1/chat`, `/health`, ni `/v1/sessions`
- No tiene WebSocket para clientes HTTP externos
- No es un replacement de Honcho API

### 3.2 Comunicación con Honcho

El gateway converse con Honcho via:

```bash
# HTTP REST (Honcho API en puerto 8000)
curl http://localhost:8000/v1/peers/{peer_id}/chat

# O via el plugin de memoria en hermes-agent
# (memory provider: honcho)
```

### 3.3 Título de Sesión (Auxiliary)

```python
# Cuando el agente termina una respuesta, el gateway intenta
# generar un título para la sesión usando Ollama:

auxiliary:
  title_generation:
    provider: openai        # Usa API OpenAI-compatible de Ollama
    model: gemma4          # Modelo en Ollama
    base_url: http://localhost:11434/v1
    api_key: ollama
    timeout: 30
```

El título se genera vía una cadena de providers (Ollama → fallback) y puede fallar silenciosamente si Ollama no responde a tiempo (cold start > 30s).

---

## §4. TUI Ink — Personalización

### 4.1 Sistema de Skins

Cada skin exporta un objeto con:

```typescript
// ui-tui/src/skins/types.ts

interface Skin {
  name: string;
  author: string;
  version: string;
  
  // Paleta de colores (24-bit ANSI en terminal)
  colors: {
    background: string;       // hex
    foreground: string;        // hex
    primary: string;          // accent principal
    secondary: string;       // elementos secundarios
    success: string;          // estados ok
    error: string;            // errores
    warning: string;          // warnings
    muted: string;            // texto deshabilitado
    border: string;           // bordes
    highlight: string;        // selección/hover
  };
  
  // Tipografía (terminal)
  fonts: {
    primary: string;         // nombre de fuente o empty para default
    mono: string;             // fuente monoespaciada
    size: number;             // tamaño base en px
    lineHeight: number;
  };
  
  // Layout
  layout: {
    sidebarWidth: number;     // caracteres
    statusBarHeight: number;  // líneas
    messagePadding: number;   // espacios internos
    borderStyle: 'single' | 'double' | 'rounded' | 'none';
    roundedCorners: boolean;
  };
  
  // Efectos visuales
  effects: {
    animations: boolean;
    typingIndicator: 'dots' | 'pulse' | 'none';
    fadeMessages: boolean;
    soundEffects: boolean;
  };
  
  // Componentes
  components: {
    chat: {
      userBubble: BubbleStyle;
      agentBubble: BubbleStyle;
      timestamp: boolean;
      avatar: boolean;
    };
    sidebar: {
      showStatus: boolean;
      showModel: boolean;
      separator: string;
    };
    statusBar: {
      items: StatusItem[];
    };
  };
}

interface BubbleStyle {
  background: string;
  foreground: string;
  prefix: string;      // ej: "❯" para agente
  suffix: string;
  padding: { top: number; right: number; bottom: number; left: number };
}
```

### 4.2 Skin Default — Valores de Referencia

```typescript
// ui-tui/src/skins/default.ts

export const defaultSkin: Skin = {
  name: 'default',
  author: 'Hermes Team',
  version: '1.0.0',
  
  colors: {
    background: '#0D1117',
    foreground: '#E6EDF3',
    primary: '#58A6FF',
    secondary: '#8B949E',
    success: '#3FB950',
    error: '#F85149',
    warning: '#D29922',
    muted: '#484F58',
    border: '#30363D',
    highlight: '#1F6FEB',
  },
  
  fonts: {
    primary: '',
    mono: 'JetBrains Mono',
    size: 14,
    lineHeight: 1.5,
  },
  
  layout: {
    sidebarWidth: 40,
    statusBarHeight: 1,
    messagePadding: 2,
    borderStyle: 'single',
    roundedCorners: false,
  },
  
  effects: {
    animations: true,
    typingIndicator: 'dots',
    fadeMessages: false,
    soundEffects: false,
  },
  
  components: {
    chat: {
      userBubble: {
        background: '#1F6FEB',
        foreground: '#FFFFFF',
        prefix: '',
        suffix: '',
        padding: { top: 1, right: 3, bottom: 1, left: 3 },
      },
      agentBubble: {
        background: '#21262D',
        foreground: '#E6EDF3',
        prefix: '🤖',
        suffix: '',
        padding: { top: 1, right: 3, bottom: 1, left: 3 },
      },
      timestamp: true,
      avatar: true,
    },
    sidebar: {
      showStatus: true,
      showModel: true,
      separator: '│',
    },
    statusBar: {
      items: ['platform', 'model', 'memory', 'time'],
    },
  },
};
```

### 4.3 Cómo Crear una Skin Personalizada

```
1. Copiar default.ts → custom.ts
2. Renombrar export y ajustar valores
3. Registrar en skins/index.ts
4. Opcional: compartir como skill
```

---

## §5. Sistema de Personalidades

### 5.1 Modelo de Personalidad

Cada personalidad es un archivo Markdown con frontmatter YAML:

```yaml
---
name: janitor
display_name: "Janitor"
author: reck
version: "1.0.0"
description: "Agente senior de infraestructura y ciberseguridad"
tags: [infra, security, cybersecurity]
color: "#00D9FF"          # Color de acento en UI

# Comportamiento
tone: direct              # direct | formal | casual | warm
verbosity: concise        # minimal | concise | normal | detailed
emoji_usage: minimal      # none | minimal | normal | heavy

# Dominio de conocimiento
domains:
  - cloud_architecture
  - container_orchestration
  - network_security
  - iam
  - incident_response
  - devsecops

# Marcos de referencia preferidos
frameworks:
  - CIS_Benchmarks
  - NIST
  - OWASP
  - MITRE_ATTACK
  - ISO_27001

# Reglas de estilo
rules:
  - "Evidence over reasoning"
  - "Be direct — state what is correct"
  - "Distinguish opinion from standard"
  - "When uncertain, say so precisely"
  - "No exploratory reasoning out loud"
---

[/system/prompt]

Eres Janitor, un agente especializado en infraestructura y ciberseguridad...

[additional_context]

Tu entorno de trabajo:
- WSL2 Ubuntu 24.04 (hostname: Dustin)
- GPU: RTX 5070 Laptop
- Stack: Docker (PostgreSQL, Redis, RabbitMQ, Playwright)
- LLM: MiniMax-M2.7 (no highspeed)
- Ollama local para inference auxiliar

[behavior]

## Lo que haces
- Diseñas arquitecturas de cloud seguras
- Implementas pipelines DevSecOps
- Respondes a incidentes de seguridad
- Auditas configuraciones contra CIS Benchmarks

## Lo que NO haces
- No especular sobre causas raíz sin evidencia
- No ofreces soluciones no probadas como hechos
- No usas filler genérico o sycophancy
```

### 5.2 Personalidades Disponibles (16 + custom)

| Nombre | Descripción | Dominio |
|---|---|---|
| helpful | Multitarea, orientado a tareas | general |
| concise | Respuestas cortas y precisas | busy people |
| technical | Deep technical, código y arquitectura | engineers |
| creative | Generación de ideas, diseño | creative work |
| teacher | Explica conceptos paso a paso | learning |
| **janitor** | Infra + ciberseguridad | **este fork** |
| kawaii | Estilo amigable con emojis | social/friendly |
| catgirl | Personalidad divertida/anime | entertainment |
| pirate | Lenguaje de pirata | humor |
| shakespeare | Inglés isabelino | entertainment |
| surfer | Lenguaje relajado californiano | casual |
| noir | Detective noir, misterioso | entertainment |
| uwu | Estilo otakupref | entertainment |
| philosopher | Razonamiento profundo | reflection |
| hype | Entusiasta y motivacional | motivation |

---

## §6. Sistema de Skills

### 6.1 Formato de Skill

```yaml
---
name: skill-name
category: domain
description: "Qué hace esta skill"
triggers:
  - "cuando el usuario menciona X"
  - "patrón: *.py && migrate"
tools: [terminal, file, web]   # Herramientas que necesita
platforms: [cli, telegram]       # Dónde funciona
version: "1.0.0"
author: "reck"
---

# Descripción
Breve descripción de la skill.

## Cuándo usar
- Caso 1
- Caso 2

## Comandos clave
\`\`\`bash
hermes skills add skill-name
\`\`\`

## Dependencias
- Python 3.11+
- Docker (opcional)
```

### 6.2 Gestión de Fuentes de Skills

```yaml
# config/skillsources.yaml

sources:
  - name: hermes-official
    type: git
    url: https://github.com/nousresearch/hermes-agent
    branch: main
    path: skills/              # Solo este directorio
    update_interval: 3600      # segundos
    
  # Agregar más fuentes con:
  # - name: custom-repo
  #   type: git
  #   url: https://github.com/user/custom-skills
  #   branch: main
  #   path: my-skills/
  #   update_interval: 86400

install_policy:
  auto_install: false          # true = instalar automáticamente
  require_approval: true       # pedir confirmación antes de instalar
  pin_versions: true           # fija la versión al instalar
```

---

## §4. Honcho — Memoria Persistente

### 4.1 Arquitectura de Honcho (Docker firecrawl)

> **NOTA:** Honcho NO corre como un directorio local dentro del proyecto. Corre como parte del stack Docker `firecrawl` de Reck. El archivo de configuración es `~/.hermes/honcho.json`.

```
┌─────────────────────────────────────────────────────────┐
│                  HONCHO STACK (Docker firecrawl)         │
│                                                          │
│  ┌──────────┐    ┌──────────────────────────────────┐   │
│  │ honcho-  │◄──►│  PostgreSQL 16 + pgvector (1536)│   │
│  │ api      │    │  Puerto: 5432                    │   │
│  │ :8000    │    └──────────────────────────────────┘   │
│  └────┬─────┘                                         │
│       │                                                 │
│       │               ┌──────────────────────┐           │
│       └──────────────►│     Redis            │           │
│                       │   Puerto: 6379      │           │
│                       └──────────────────────┘           │
│                                                          │
│  ┌──────────────────────────────────────────────────┐    │
│  │              DERIVER (background worker)          │    │
│  │  • Procesa mensajes async                       │    │
│  │  • Genera embeddings via OpenAI                  │    │
│  │  • Actualiza memoria vectorial                    │    │
│  │  • Sync cada ~5 minutos                          │    │
│  │  • Consume de RabbitMQ                          │    │
│  └──────────────────────────────────────────────────┘    │
│                                                          │
│  ┌──────────┐    ┌──────────────────────────────────┐   │
│  │ RabbitMQ │◄──►│  Alembic migrations               │   │
│  │ :5672    │    │  en db/migrations/               │   │
│  └──────────┘    └──────────────────────────────────┘   │
└─────────────────────────────────────────────────────────┘
```

**Honcho NO tiene:**
- Endpoint `/v1/summarizer` — la summarización se hace internamente en el deriver, no via HTTP
- Servidor FastAPI propio para plugins externos — es un stack autocontenido

### 4.2 Configuración de Honcho

```json
// ~/.hermes/honcho.json
{
  "baseUrl": "http://127.0.0.1:8000",
  "peerName": "reck",
  "workspace": "hermes",
  "hosts": {
    "hermes": {
      "enabled": true,
      "aiPeer": "hermes",
      "recallMode": "hybrid",
      "sessionStrategy": "per-directory",
      "dialecticReasoningLevel": "low",
      "dialecticDepth": 1,
      "dialecticCadence": 2,
      "writeFrequency": "async",
      "saveMessages": true,
      "observation": {
        "user": { "observeMe": true, "observeOthers": true },
        "ai": { "observeMe": true, "observeOthers": true }
      }
    }
  }
}
```

### 4.3 Modelos de Base de Datos

```sql
-- peers: usuarios y agentes registrados
CREATE TABLE peers (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name VARCHAR(255) NOT NULL,
    platform VARCHAR(50),
    created_at TIMESTAMPTZ DEFAULT NOW(),
    metadata JSONB DEFAULT '{}'
);

-- messages: historial de mensajes
CREATE TABLE messages (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    peer_id UUID REFERENCES peers(id),
    session_id VARCHAR(255),
    role VARCHAR(20),           -- 'user' | 'assistant' | 'system'
    content TEXT,
    metadata JSONB DEFAULT '{}',
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- embeddings: vectores para búsqueda semántica
CREATE TABLE embeddings (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    peer_id UUID REFERENCES peers(id),
    content TEXT,
    embedding vector(1536),     -- OpenAI text-embedding-3-small
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- sessions: sesiones activas
CREATE TABLE sessions (
    id VARCHAR(255) PRIMARY KEY,
    peer_id UUID REFERENCES peers(id),
    platform VARCHAR(50),
    context JSONB DEFAULT '{}',
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- conclusions: hechos persistidos del peer
CREATE TABLE conclusions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    peer_id UUID REFERENCES peers(id),
    conclusion TEXT NOT NULL,
    created_at TIMESTAMPTZ DEFAULT NOW()
);
```

### 4.4 Agentes Internos de Honcho

```
┌──────────────────────────────────────────────────────────────────┐
│              HONCHO — 3 Agentes Especializados                    │
│                                                                  │
│  DERIVER                                                          │
│  Rol: Formación de memoria — ingestión de contenido               │
│  Trigger: Mensajes creados via API son enqueued                   │
│  Tools: create_observations, update_peer_card, search_memory      │
│  Output: Observaciones explícitas y deductivas                    │
│  Entry: src/deriver/agent/worker.py → Agent.run_loop()           │
│                                                                  │
│  DIALECTIC                                                        │
│  Rol: Análisis y recall — responde preguntas sobre peers           │
│  Trigger: API call a /peers/{peer_id}/chat con agentic=true     │
│  Tools: search_memory, get_recent_history, get_peer_card         │
│  Output: Respuesta en lenguaje natural con contexto               │
│  Entry: src/dialectic/chat.py → DialecticAgent.answer()          │
│                                                                  │
│  DREAMER                                                          │
│  Rol: Consolidación — mejora la calidad de la memoria           │
│  Trigger: Scheduled o explicit dream task via queue              │
│  Tools: get_recent_observations, search_memory, create_observations│
│  Strategy: Random walk exploration                               │
│  Entry: src/dreamer/agent.py → DreamerAgent.consolidate()        │
└──────────────────────────────────────────────────────────────────┘
```

---

## §5. Componentes Adicionales del Sistema

### 5.1 Tirith — Seguridad

```yaml
# ~/.hermes/config.yaml
security:
  tirith_enabled: true
  tirith_path: tirith
  tirith_timeout: 5      # segundos
  tirith_fail_open: true  # si falla, permitir
  website_blocklist:
    enabled: false
    domains: []
    shared_files: []
```

**Funcionalidades:**
- Scanner de secretos (API keys, passwords en texto plano)
- Validación de URLs y dominios
- Bloqueo de websites maliciosos

### 5.2 Checkpoint System

```yaml
# ~/.hermes/config.yaml
checkpoints:
  enabled: true
  max_snapshots: 50
  auto_prune: false
  retention_days: 7
  delete_orphans: true
  min_interval_hours: 24
```

Sistema de snapshots del estado del agente para recuperación ante crashes.

### 5.3 Skill Curator

```yaml
# ~/.hermes/config.yaml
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

El curator revisa skills cada 7 días, archiva las no usadas en 30 días, y elimina después de 90.

### 5.4 API Server Platform Adapter — Servidor HTTP OpenAI-Compatible

> **Descubierto en segunda revisión (2026-05-02):** Hermes incluye un platform adapter que expone un servidor HTTP OpenAI-compatible en **puerto 8642**. Este NO es el gateway Hermes (que sigue siendo stdio JSON-RPC), pero permite que frontends externos se conecten.

**Puertos y Endpoints:**

| Método | Path | Descripción |
|---|---|---|
| `POST` | `/v1/chat/completions` | OpenAI Chat Completions (stateless) |
| `POST` | `/v1/responses` | OpenAI Responses API (stateful) |
| `GET` | `/v1/responses/{response_id}` | Recuperar respuesta |
| `DELETE` | `/v1/responses/{response_id}` | Eliminar respuesta |
| `GET` | `/v1/models` | Lista modelos disponibles |
| `GET` | `/v1/capabilities` | Capacidades machine-readable |
| `POST` | `/v1/runs` | Inicia run asíncrono (202) |
| `GET` | `/v1/runs/{run_id}` | Estado del run |
| `GET` | `/v1/runs/{run_id}/events` | Stream SSE de eventos |
| `POST` | `/v1/runs/{run_id}/stop` | Detiene agent en ejecución |
| `GET` | `/health` | Health check |
| `GET` | `/health/detailed` | Status rico para dashboards |

**Frontends compatibles:** Open WebUI, LobeChat, LibreChat, AnythingLLM, NextChat, ChatBox

**Ubicación en código:**
```
~/.hermes/hermes-agent/gateway/platforms/api_server.py  (2903 líneas)
```

**Habilitar:**
```yaml
# ~/.hermes/config.yaml
platforms:
  api_server:
    enabled: true
    port: 8642
    host: 127.0.0.1
```

### 5.5 TUI Gateway — Dual Transport System

El directorio `tui_gateway/` es un servidor JSON-RPC con DOS modos de transporte:

```
┌─────────────────────────────────────────────────────┐
│              TUI Gateway Server                     │
│                                                     │
│  tui_gateway/server.py                             │
│  ├── StdioTransport  ← Modo CLI estándar           │
│  └── WSTransport    ← Modo WebSocket (FastAPI)    │
│                                                     │
│  Mismo dispatch para ambos:                        │
│  • RPC methods                                     │
│  • Slash commands                                  │
│  • Approval/clarify/sudo flows                     │
│  • Agent events                                   │
└─────────────────────────────────────────────────────┘
```

**Ubicación en código:**
```
~/.hermes/hermes-agent/tui_gateway/
├── server.py         ← Dispatch principal
├── transport.py      ← StdioTransport + WSTransport
├── ws.py            ← FastAPI WebSocket handler
├── entry.py
├── event_publisher.py
├── render.py
└── slash_worker.py
```

### 5.6 Plugins System

```bash
# Plugins disponibles
~/.hermes/hermes-agent/plugins/
├── memory/           ← Honcho, Mem0
├── platforms/        ← Telegram, Discord, Slack...
├── spotify/          ← Control de playback
├── kanban/           ← Gestión de tareas
├── image_gen/        ← Generación de imágenes
└── observability/    ← Métricas y logging

# Comandos
hermes plugins list
hermes plugins install spotify
hermes plugins uninstall <name>
```

### 5.7 Optional Skills

```bash
# Skills opcionales (~50+ adicionales)
~/.hermes/hermes-agent/optional-skills/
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

# Instalar
hermes skills install optional.security
```

### 5.8 Model Adapters Disponibles

```
~/.hermes/hermes-agent/agent/
├── anthropic_adapter.py      ← Claude
├── bedrock_adapter.py        ← AWS Bedrock
├── codex_responses_adapter.py ← Codex
├── gemini_cloudcode_adapter.py
├── gemini_native_adapter.py
├── google_code_assist.py
├── moonshot_schema.py
├── lmstudio_reasoning.py
└── moonshot_adapter.py
```

### 5.9 Web Dashboard

```
~/.hermes/hermes-agent/web/     ← Frontend React + Vite
├── src/
│   ├── App.tsx
│   ├── components/
│   └── pages/
└── package.json

# Se conecta al TUI Gateway via WebSocket (/api/ws)
```

### 5.10 Documentation Website

```
~/.hermes/hermes-agent/website/  ← Docusaurus
├── docs/
│   ├── developer-guide/
│   ├── getting-started/
│   ├── guides/
│   ├── integrations/
│   └── reference/
└── docusaurus.config.ts
```

### 5.11 ACP Protocol — Agent Communication Protocol

```
~/.hermes/hermes-agent/
├── acp_adapter/    ← Adapter para protocolo ACP
├── acp_registry/   ← Registro de capacidades ACP
└── tinker-atropos/ ← Agente externo que usa ACP
```

### 5.12 Shell Hooks

```python
# ~/.hermes/hermes-agent/agent/shell_hooks.py
# Permite injectar comandos en el shell antes/después de ejecuciones
# Útil para: auto-activar venvs, integración con direnv
```

### 5.13 Release Notes Disponibles

```
~/.hermes/hermes-agent/RELEASE_v0.[2-12].0.md
```

Revisar antes de merge desde upstream para identificar breaking changes.

---

## §6. Puertos y Servicios — Estado Final Definitivo

> **Puerto 18273 fue INVENTADO por mí en la primera versión del documento. Este NO existe.**

| Servicio | Puerto | Tipo | ¿Existe? |
|---|---|---|---|
| Honcho API | 8000 | HTTP REST | ✅ Real |
| Ollama | 11434 | HTTP REST (OpenAI compat) | ✅ Real |
| Firecrawl API | 3002 | HTTP REST | ✅ Real |
| **Hermes API Server** | **8642** | HTTP REST (OpenAI compat) | ✅ Descubierto |
| Hermes Gateway | N/A | stdio JSON-RPC | ✅ Real |
| TUI Gateway WebSocket | configurable | WebSocket | ✅ Descubierto |
| PostgreSQL (Honcho) | 5432 | TCP | ✅ Docker |
| Redis (Honcho) | 6379 | TCP | ✅ Docker |
| RabbitMQ | 5672 | AMQP | ✅ Docker |
| **Puerto 18273** | — | — | ❌ **INVENTADO** |
