# Hermes Fork — Documentación para el Agente Desarrollador

> **Estado:** En desarrollo
> **Fork de:** [nousresearch/hermes-agent](https://github.com/nousresearch/hermes-agent)
> **Maintainer:** reck

---

## 📋 Índice de Documentación

| Documento | Descripción |
|---|---|
| [01-ARQUITECTURA-TECNICA.md](./docs/01-ARQUITECTURA-TECNICA.md) | Arquitectura completa del sistema, componentes, stack tecnológico, **API Server en puerto 8642** |
| [02-DISEÑO-TUI-PERSONALIZADO.md](./docs/02-DISEÑO-TUI-PERSONALIZADO.md) | Sistema de skins dual (YAML activo + TypeScript futuro), layout, animaciones |
| [03-PERSONALIDADES-SKILLS.md](./docs/03-PERSONALIDADES-SKILLS.md) | SOUL.md, display personalities, sistema de skills, fuentes externas |
| [04-GIT-SYNC-AUTOMATION.md](./docs/04-GIT-SYNC-AUTOMATION.md) | Automatización de sync con upstream via git |
| [05-GUIA-INSTALACION.md](./docs/05-GUIA-INSTALACION.md) | Guía completa de instalación (Docker y manual) |
| [06-ENDPOINTS-API.md](./docs/06-ENDPOINTS-API.md) | Honcho API (puerto 8000) y API Server Hermes (puerto 8642) |
| [07-CORRECCIONES-Y-GAPS.md](./docs/07-CORRECCIONES-Y-GAPS.md) | Revisión post-creación: errores corregidos, gaps llenados |
| [08-COMPONENTES-FALTANTES.md](./docs/08-COMPONENTES-FALTANTES.md) | Segunda revisión: componentes descubiertos (API Server, TUI Gateway, plugins) |

---

## 🎯 Visión del Fork

Este fork personaliza Hermes con:

- **Nombre del agente:** `Janitor` (agente senior de infraestructura y ciberseguridad)
- **TUI personalizado:** skin `janitor-dark` (cyan neón sobre fondo oscuro)
- **Skills curadas:** ~95 skills disponibles, fuentes configurables
- **Integraciones:** CLI + Telegram (expandible)
- **Git sync automatizado:** para recibir actualizaciones de upstream

---

## 🔧 Stack Tecnológico

> ⚠️ **CORRECCIÓN (2026-05-02):** La información de puertos ha sido corregida. El gateway Hermes NO es FastAPI en puerto 18273. Ver `07-CORRECCIONES-Y-GAPS.md` para detalles.

```
Hermes CLI + Gateway:  Python (stdio JSON-RPC, NO HTTP)
TUI (futuro):          React + Ink
LLM:                   MiniMax-M2.7 (Anthropic-compatible API)
Embeddings:            OpenAI text-embedding-3-small
Memoria:               Honcho (PostgreSQL + pgvector) en Docker firecrawl
Cache:                 Redis (Docker firecrawl)
Cola:                  RabbitMQ (Docker firecrawl)
OLLAMA:                gemma4:e2b en localhost:11434
Honcho API:            http://127.0.0.1:8000 (único endpoint HTTP)
Firecrawl:             localhost:3002
```

---

## 📁 Estructura del Proyecto

> ⚠️ **NOTA:** Esta carpeta (`hermes-fork/`) es SOLO documentación. El código real de Hermes vive en `~/.hermes/hermes-agent/` y el proyecto home es `~/.hermes/` (HERMES_HOME).

```
hermes-fork/                    ← ESTE proyecto (documentación en Desktop)
├── docs/                       # Documentación técnica
│   ├── 01-ARQUITECTURA-TECNICA.md
│   ├── 02-DISEÑO-TUI-PERSONALIZADO.md
│   ├── 03-PERSONALIDADES-SKILLS.md
│   ├── 04-GIT-SYNC-AUTOMATION.md
│   ├── 05-GUIA-INSTALACION.md
│   ├── 06-ENDPOINTS-API.md
│   └── 07-CORRECCIONES-Y-GAPS.md    ← Revisión y correcciones
├── scripts/                    # Scripts útiles
│   ├── git-sync.sh           # Sync con upstream
│   └── install-deps.sh       # Instalador
└── git/
    └── WORKFLOW.md           # Convenciones git

# El código real está en:
~/.hermes/                     ← HERMES_HOME (root del proyecto)
├── SOUL.md                    ← Identidad del agente
├── config.yaml                ← Configuración
├── hermes-agent/             ← Código fuente (git fork)
├── skills/                   ← ~30 categorías de skills
└── skins/                   ← CLI skins YAML
## 🚀 Inicio Rápido

```bash
# 1. Clonar
git clone git@github.com:reck/hermes-fork.git
cd hermes-fork

# 2. Configurar
cp config/.env.example config/.env
# Editar config/.env con tus API keys

# 3. Iniciar
docker compose up -d

# 4. Verificar
curl http://localhost:18273/health
```

---

## 🔄 Sincronización con Upstream

```bash
# Ver script
./scripts/git-sync.sh

# Opciones:
#  1) Fetch + Status
#  2) Ver cambios upstream (preview)
#  3) Merge upstream (estrategia merge)
#  4) Rebase sobre upstream
#  5) Merge selectivo por directorio
#  6) Auto-resolve conflictos
#  7) Crear PR
```

Ver [04-GIT-SYNC-AUTOMATION.md](./04-GIT-SYNC-AUTOMATION.md) para detalles completos.

---

## 🧠 Personalización de la Identidad

### SOUL.md (Comportamiento del Agente)

```bash
# Editar identidad
nano ~/.hermes/SOUL.md

# Cambiar personalidad en tiempo real
/personality janitor
/personality kawaii
/personality list
```

### TUI Skins

```bash
# Los skins están en ui-tui/src/skins/
# Para crear un skin custom:
cp ui-tui/src/skins/default.ts ui-tui/src/skins/custom.ts
# Editar y registrar en index.ts
```

Ver [02-DISEÑO-TUI-PERSONALIZADO.md](./02-DISEÑO-TUI-PERSONALIZADO.md) para guía completa.

---

## 📦 Gestión de Skills

```bash
# Listar skills
hermes skills list

# Instalar skill
hermes skills add opencode

# Buscar por categoría
hermes skills search --category mlops

# Agregar fuente externa
hermes skills source add --name custom --url <git-url>
```

Ver [03-PERSONALIDADES-SKILLS.md](./03-PERSONALIDADES-SKILLS.md) para detalles.

---

## 🛠️ API Endpoints

| Método | Endpoint | Descripción |
|---|---|---|
| GET | `/health` | Health check |
| POST | `/v1/chat` | Chat completo |
| POST | `/v1/chat/stream` | Chat con streaming |
| GET | `/v1/sessions` | Listar sesiones |
| GET | `/v1/memory/search` | Búsqueda en memoria |
| WS | `/gateway/ws` | WebSocket |

Ver [06-ENDPOINTS-API.md](./06-ENDPOINTS-API.md) para documentación completa.

---

## ⚠️ Errores Conocidos y Soluciones

| Error | Causa | Solución |
|---|---|---|
| `error code: 2061` | MiniMax highspeed no disponible | Usar `MiniMax-M2.7` sin `highspeed` |
| HTTP 404 en title | Ollama cold start > 30s | Pre-cargar modelo con `ollama run gemma4:e2b` |
| `Missing API key` | Honcho transport mal configurado | Verificar `HONCHO_TRANSPORT=openai` en .env |

---

## 📝 Notas para el Desarrollador

- **No especules** — cita estándares y documentación
- **Evidence over reasoning** — muestra la solución correcta directamente
- **Sé conciso** — profundidad solo cuando el tema lo demande
- **Distinge opinión de estándar** — cuando algo es best practice, indica la fuente
- **Cuando no sepas** — dilo con precisión y sugiere dónde buscar

---

## 🔗 Links Útiles

- [Repositorio upstream](https://github.com/nousresearch/hermes-agent)
- [Documentación Hermes](https://hermes-agent.nousresearch.com/docs)
- [MiniMax API Docs](./minimax-docs/)
