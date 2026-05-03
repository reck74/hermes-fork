# Guía de Instalación — Hermes Fork

> **Para el agente desarrollador:** este documento contiene las instrucciones completas de instalación del fork, desde cero, tanto en Docker como en modo manual.

---

## §1. Requisitos Previos

### 1.1 Hardware Mínimo

| Recurso | Mínimo | Recomendado |
|---|---|---|
| RAM | 8 GB | 16+ GB |
| VRAM | 4 GB (para Ollama) | 8 GB |
| Almacenamiento | 20 GB | 50 GB |
| OS | WSL2 Ubuntu 24.04 / macOS / Linux | Igual |

### 1.2 Software Requerido

```
- Git
- Docker + Docker Compose
- Python 3.11+
- Node.js 18+ (para ui-tui)
- curl, wget
```

### 1.3 Verificar Instalación

```bash
# Verificar versiones
git --version          # >= 2.40
docker --version       # >= 24.0
python3 --version      # >= 3.11
node --version         # >= 18
npm --version          # >= 9

# Verificar Docker
docker ps              # debe responder sin error
docker compose version  # >= 2.20
```

---

## §2. Instalación con Docker (Recomendado)

### 2.1 Clonar el Repositorio

```bash
# Si es un fork nuevo
git clone git@github.com:reck/hermes-fork.git
cd hermes-fork

# Si es instalación desde cero (fork oficial)
git clone git@github.com:nousresearch/hermes-agent.git hermes-fork
cd hermes-fork

# Agregar upstream
git remote add upstream git@github.com:nousresearch/hermes-agent.git
```

### 2.2 Configurar Variables de Entorno

```bash
# Copiar ejemplo
cp config/.env.example config/.env

# Editar con tus credenciales
nano config/.env
```

**Variables obligatorias:**

```bash
# ===== LLM (MiniMax) =====
LLM_ANTHROPIC_API_KEY=sk-cp-your-minimax-key-here

# ===== Embeddings (OpenAI) =====
LLM_OPENAI_API_KEY=sk-proj-your-openai-key-here

# ===== Honcho =====
HONCHO_TRANSPORT=openai
HONCHO_BASE_URL=https://api.minimax.io/v1
HONCHO_MODEL_NAME=MiniMax-M2.7

# ===== Ollama (para inference auxiliar) =====
OLLAMA_BASE_URL=http://host.docker.internal:11434
OLLAMA_MODEL=gemma4:e2b

# ===== Gateway =====
HERMES_GATEWAY_PORT=18273
HERMES_GATEWAY_HOST=0.0.0.0

# ===== Telegram (opcional) =====
TELEGRAM_BOT_TOKEN=your-telegram-bot-token

# ===== Spotify (opcional) =====
SPOTIFY_CLIENT_ID=your-spotify-client-id
SPOTIFY_CLIENT_SECRET=your-spotify-client-secret
```

### 2.3 Configurar Ollama en el Host

```bash
# Instalar Ollama (en el host, fuera de Docker)
curl -fsSL https://ollama.com/install.sh | sh

# Descargar modelo para inference auxiliar
ollama pull gemma4:e2b

# Verificar que está corriendo
ollama list

# Para que Docker acceda al host, asegurar que Ollama escucha en 0.0.0.0
# Crear /etc/systemd/system/ollama.service.d/override.conf
[Service]
Environment="OLLAMA_HOST=0.0.0.0"
```

### 2.4 Construir e Iniciar

```bash
# Construir imágenes Docker
docker compose build

# Iniciar todos los servicios
docker compose up -d

# Ver estado
docker compose ps

# Ver logs
docker compose logs -f
```

### 2.5 Verificar Instalación

```bash
# Health check del gateway
curl http://localhost:18273/health

# Health check de Honcho API
curl http://localhost:8000/health

# Ver logs
docker compose logs -f gateway
```

---

## §3. Instalación Manual (Sin Docker)

### 3.1 Estructura de Directorios

```
hermes-fork/
├── gateway/           # Python FastAPI
├── ui-tui/            # React + Ink
├── honcho/            # Honcho API
├── skills/            # Skills del agente
└── config/            # Archivos de config
```

### 3.2 Python Environment

```bash
# Crear venv
python3 -m venv venv
source venv/bin/activate

# Instalar uv (recomendado para velocidad)
curl -LsSf https://astral.sh/uv/install.sh | sh
source $HOME/.cargo/env

# Instalar dependencias con uv
uv sync
```

### 3.3 Base de Datos

```bash
# PostgreSQL
sudo apt install postgresql-15

# Crear usuario y base de datos
sudo -u postgres psql << 'EOF'
CREATE USER honcho WITH PASSWORD 'honcho';
CREATE DATABASE honcho OWNER honcho;
EOF

# Instalar pgvector
sudo apt install postgresql-15-pgvector

# Habilitar extensión pgvector
sudo -u postgres psql -d honcho -c "CREATE EXTENSION IF NOT EXISTS vector;"
```

### 3.4 Redis

```bash
sudo apt install redis-server
sudo systemctl enable redis-server
sudo systemctl start redis-server
```

### 3.5 RabbitMQ

```bash
sudo apt install rabbitmq-server
sudo systemctl enable rabbitmq-server
sudo systemctl start rabbitmq-server
```

### 3.6 Honcho Migrations

```bash
cd honcho
alembic upgrade head
```

### 3.7 Iniciar Servicios

```bash
# Terminal 1: Honcho API
cd honcho
uv run python -m uvicorn app.main:app --host 0.0.0.0 --port 8000

# Terminal 2: Deriver
cd honcho
uv run python -m deriver

# Terminal 3: Gateway
cd gateway
uv run python -m uvicorn main:app --host 0.0.0.0 --port 18273

# Terminal 4: TUI
cd ui-tui
npm install
npm run dev
```

---

## §4. Configuración del Agente

### 4.1 Configurar Identidad (Janitor)

```bash
# Copiar personalidad Janitor
cp config/personalities/janitor.md ~/.hermes/personalities/

# Configurar como default en config.yaml
hermes config set personality.default janitor

# Verificar
hermes config get personality.default
```

### 4.2 Configurar TUI Skin

```bash
# En config.yaml, especificar el skin
# Ver docs/02-DISEÑO-TUI-PERSONALIZADO.md para opciones
```

### 4.3 Conectar Telegram

```bash
# Crear bot via @BotFather en Telegram
# Obtener bot token

# Agregar a config.yaml
hermes config set platforms.telegram.enabled true
hermes config set platforms.telegram.bot_token "TU_BOT_TOKEN"

# Reiniciar gateway
hermes gateway restart
```

### 4.4 Conectar Ollama

```bash
# Asegurar que Ollama está corriendo
ollama serve &

# Configurar gateway
hermes config set auxiliary.ollama.base_url http://localhost:11434/v1
hermes config set auxiliary.title.provider ollama
hermes config set auxiliary.title.model gemma4:e2b
hermes config set auxiliary.title_generation.provider ollama
hermes config set auxiliary.title_generation.model gemma4:e2b

# Pre-cargar modelo (reduce cold start)
ollama run gemma4:e2b
```

---

## §5. Sincronización con Git Upstream

### 5.1 Configurar Remotes

```bash
git remote -v
# Debe mostrar:
# origin    git@github.com:reck/hermes-fork.git (fetch)
# origin    git@github.com:reck/hermes-fork.git (push)
# upstream  git@github.com:nousresearch/hermes-agent.git (fetch)
# upstream  git@github.com:nousresearch/hermes-agent.git (push)
```

### 5.2 Script de Sync

```bash
# Hacer ejecutable
chmod +x scripts/git-sync.sh

# Ejecutar
./scripts/git-sync.sh

# Opciones:
#  1) Fetch + Status
#  2) Ver cambios upstream
#  3) Merge upstream (merge)
#  4) Rebase sobre upstream
#  5) Merge selectivo por directorio
#  6) Auto-resolve conflictos
#  7) Crear PR
```

---

## §6. Troubleshooting

### 6.1 Docker — Puerto en Uso

```bash
# Ver qué está usando el puerto
sudo lsof -i :18273
sudo lsof -i :8000

# Matar proceso o cambiar puerto en config
```

### 6.2 Ollama — Timeout en Respuesta

```
Síntoma: HTTP 404 en title generation
Causa: gemma4 cold start tarda >30s
Solución: Pre-cargar modelo con `ollama run gemma4:e2b`
```

### 6.3 MiniMax — Error 2061

```
Síntoma: "error code: 2061"
Causa: Modelo highspeed no disponible en plan
Solución: Usar "MiniMax-M2.7" (sin "highspeed")
```

### 6.4 Honcho — Tablas No Creadas

```bash
cd honcho
alembic upgrade head
```

### 6.5 Permisos de Docker

```bash
# Si aparece "permission denied: /var/run/docker.sock"
sudo usermod -aG docker $USER
# Cerrar sesión y volver a entrar
```

---

## §7. Estructura de Archivos Post-Instalación

```
~/.hermes/
├── config.yaml              # Config principal
├── SOUL.md                  # Identity del agente
├── personalities/
│   └── janitor.md          # Personalidad activa
├── skills/                  # Skills instaladas (~95)
│   ├── SKILL.md
│   └── ... (categorías)
├── memory/                  # Memoria honcho (si local)
├── sessions/                # Sesiones guardadas
└── plugins/                 # Plugins adicionales

hermes-fork/                 # Repo git
├── gateway/
├── ui-tui/
├── honcho/
├── skills/
├── config/
│   ├── config.yaml.example
│   └── .env.example
├── scripts/
│   ├── git-sync.sh
│   └── install-deps.sh
└── docs/
```

---

## §8. Actualización del Fork

### 8.1 Desde Upstream

```bash
git fetch upstream
git checkout main
git merge upstream/main
# Resolver conflictos si hay
git push origin main
```

### 8.2 Reconstruir Docker

```bash
docker compose down
docker compose build --no-cache
docker compose up -d
```

---

## §9. Desinstalación

### 9.1 Docker

```bash
docker compose down -v  # -v elimina volúmenes
docker compose rm
```

### 9.2 Datos Locales

```bash
# Eliminar datos de usuario
rm -rf ~/.hermes
rm -rf ~/.config/hermes

# Eliminar datos de Honcho (PostgreSQL)
sudo -u postgres dropdb honcho
sudo -u postgres dropuser honcho
```

---

## §10. Quick Reference

```bash
# Iniciar todo
docker compose up -d

# Ver logs
docker compose logs -f gateway

# Reiniciar gateway
hermes gateway restart

# Verificar estado
curl http://localhost:18273/health

# Cambiar personalidad
/personality janitor

# Ver skills
hermes skills list

# Sync upstream
./scripts/git-sync.sh
```
