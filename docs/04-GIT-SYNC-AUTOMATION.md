# Git Sync Automation — Sincronización con Upstream

> **Para el agente desarrollador:** este documento describe el proceso completo para mantener el fork sincronizado con el repositorio upstream de Hermes, incluyendo scripts de automatización y flujo de trabajo recomendado.

---

## §1. Modelo de Git para el Fork

### 1.1 Estructura de Remotes

```bash
# Remote principal — tu fork en GitHub
origin    git@github.com:reck/hermes-fork.git

# Remote upstream — repositorio oficial de Hermes
upstream  git@github.com:nousresearch/hermes-agent.git
```

### 1.2 Ramas

| Rama | Propósito | Protección |
|---|---|---|
| `main` | Rama estable del fork | No push directo |
| `main-custom` | Personalizaciones del fork | Push directo OK |
| `upstream-sync` | Para capturar cambios de upstream | Rebase only |
| `feature/*` | Features propias del fork | Rebase only |

### 1.3 Flujo de Trabajo Visual

```
upstream/main ─── A ─── B ─── C
                                \
                                 ─── merge / rebase
                                /
main ─── P ─── Q ─── R ─── S ─── T
        │       │
        │       └── Tus cambios personalizados
        └── Configuración inicial
```

---

## §2. Configuración Inicial del Fork

### 2.1 Clonar y configurar

```bash
# Opción A: Crear fork desde cero
git init hermes-fork
cd hermes-fork
git remote add upstream git@github.com:nousresearch/hermes-agent.git
git remote add origin git@github.com:reck/hermes-fork.git

# Opción B: Clonar fork existente y agregar upstream
git clone git@github.com:reck/hermes-fork.git
cd hermes-fork
git remote add upstream git@github.com:nousresearch/hermes-agent.git
```

### 2.2 Proteger la rama main

```bash
# En GitHub: Settings → Branches → Branch protection rules
# Para CLI (gitleaks o similar):

cat >> .git/hooks/pre-push << 'EOF'
#!/bin/bash
BRANCH=$(git symbolic-ref --short HEAD)
if [ "$BRANCH" = "main" ]; then
    echo "Error: No puedes hacer push directo a main."
    echo "Usa una rama de feature y crea un PR."
    exit 1
fi
EOF
chmod +x .git/hooks/pre-push
```

### 2.3 Archivo git-branch-protector (opcional)

```yaml
# .git-branch-protector.yaml
protected:
  - main
  - upstream-sync
  
allowed_force_push:
  - feature/*
  - upstream-sync
  
require_pr:
  - main
  - main-custom
```

---

## §3. Script de Sincronización — git-sync.sh

```bash
#!/bin/bash
# scripts/git-sync.sh
# Sincroniza el fork con upstream de forma automatizada

set -euo pipefail

# === Configuración ===
REPO_DIR="${REPO_DIR:-$HOME/hermes-fork}"
UPSTREAM_REMOTE="upstream"
MAIN_BRANCH="main"
UPSTREAM_BRANCH="upstream/main"
LOG_FILE="$REPO_DIR/.git/sync.log"

# Colores
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# === Funciones ===
log() {
    echo -e "[$(date '+%Y-%m-%d %H:%M:%S')] $1" | tee -a "$LOG_FILE"
}

info()  { log "${BLUE}[INFO]${NC} $1"; }
ok()    { log "${GREEN}[OK]${NC}   $1"; }
warn()  { log "${YELLOW}[WARN]${NC} $1"; }
error() { log "${RED}[ERROR]${NC} $1"; exit 1; }

fetch_upstream() {
    info "Fetching upstream..."
    cd "$REPO_DIR"
    git fetch "$UPSTREAM_REMOTE" --tags --prune || error "Fetch failed"
    ok "Upstream fetch complete"
}

check_status() {
    info "Checking local status..."
    cd "$REPO_DIR"
    
    # Archivos modificados sin commit
    if ! git diff --quiet; then
        warn "Hay cambios sin commit:"
        git diff --stat
        return 1
    fi
    
    # Commits sin pushear
    if [ -n "$(git log origin/main..main)" ]; then
        warn "Hay commits sin pushear a origin"
        return 1
    fi
    
    ok "Status limpio"
    return 0
}

get_upstream_changes() {
    info "Analizando cambios de upstream..."
    cd "$REPO_DIR"
    
    # Cambios entre upstream/main y nuestra main
    COMMITS_BEHIND=$(git rev-list --count "$UPSTREAM_BRANCH..main" 2>/dev/null || echo 0)
    COMMITS_AHEAD=$(git rev-list --count "main..$UPSTREAM_BRANCH" 2>/dev/null || echo 0)
    
    echo ""
    echo "  Tu fork está:"
    echo "    - COMMITS DETRÁS de upstream: $COMMITS_BEHIND"
    echo "    - COMMITS ADELANTE de upstream: $COMMITS_AHEAD"
    echo ""
    
    if [ "$COMMITS_BEHIND" -eq 0 ] && [ "$COMMITS_AHEAD" -eq 0 ]; then
        ok "Fork está sincronizado con upstream"
        return 0
    fi
    
    if [ "$COMMITS_BEHIND" -gt 0 ]; then
        warn "Upstream tiene $COMMITS_BEHIND commit(s) nuevo(s)"
        
        # Mostrar los últimos 5 commits de upstream
        echo ""
        echo "  Últimos cambios en upstream:"
        git log --oneline "$UPSTREAM_BRANCH" -5 | while read -r line; do
            echo "    $line"
        done
        echo ""
    fi
    
    return 1
}

merge_upstream() {
    local STRATEGY="${1:-merge}"  # merge | rebase | squash
    
    info "Mergeando upstream ($STRATEGY mode)..."
    cd "$REPO_DIR"
    
    case "$STRATEGY" in
        merge)
            git merge "$UPSTREAM_BRANCH" -m "Merge upstream/main into main"
            ;;
        rebase)
            git rebase "$UPSTREAM_BRANCH"
            ;;
        squash)
            git merge --squash "$UPSTREAM_BRANCH"
            git commit -m "Squash: Incorporate upstream changes from $(git rev-parse --short HEAD)"
            ;;
    esac
}

sync选择性() {
    # Función interactiva para merge selectivo
    info "Modo selectivo: elige qué ramas合并"
    echo ""
    echo "  1) Sincronizar solo archivos de configuración (config/, .env.example)"
    echo "  2) Sincronizar solo UI (ui-tui/)"
    echo "  3) Sincronizar solo gateway/"
    echo "  4) Sincronizar solo docs/"
    echo "  5) Sincronizar TODO (merge completo)"
    echo "  6) Salir sin hacer nada"
    echo ""
    read -p "Selecciona una opción [1-6]: " choice
    
    case "$choice" in
        1) selective_sync "config/" ;;
        2) selective_sync "ui-tui/" ;;
        3) selective_sync "gateway/" ;;
        4) selective_sync "docs/" ;;
        5) merge_upstream "merge" ;;
        6) info "Saliendo..."; exit 0 ;;
        *) error "Opción inválida" ;;
    esac
}

selective_sync() {
    local SUBDIR="$1"
    info "Sincronizando solo $SUBDIR..."
    cd "$REPO_DIR"
    
    # Crear rama temporal
    git checkout -b "sync-$SUBDIR-$(date +%Y%m%d)" "$UPSTREAM_BRANCH"
    
    # Copiar archivos del upstream al directorio específico
    git checkout main -- "$SUBDIR" 2>/dev/null || true
    
    # Commit
    git add "$SUBDIR"
    git commit -m "Sync $SUBDIR from upstream"
    
    # Volver a main y cherry-pick
    git checkout main
    git cherry-pick "sync-$SUBDIR-$(date +%Y%m%d)"
    
    # Limpiar
    git branch -D "sync-$SUBDIR-$(date +%Y%m%d)"
    
    ok "Sync de $SUBDIR completado"
}

auto_resolve() {
    # Resolución automática de conflictos comunes
    info "Intentando resolución automática..."
    cd "$REPO_DIR"
    
    # Conflicts en archivos que NO son personalizaciones
    CONFLICT_FILES=$(git diff --name-only --diff-filter=U)
    
    for file in $CONFLICT_FILES; do
        case "$file" in
            # Archivos que sabemos que siempre podemos tomar de upstream
            gateway/main.py|gateway/config.py)
                info "Tomando upstream para $file"
                git checkout --theirs "$file"
                git add "$file"
                ;;
            # Archivos de config que queremos mantener propios
            config/config.yaml|config/.env)
                info "Manteniendo versión local de $file"
                git checkout --ours "$file"
                git add "$file"
                ;;
            # Docs — upstream gana si es más nuevo
            docs/*.md)
                upstream_time=$(git log -1 --format="%at" -- "$UPSTREAM_BRANCH:$file" 2>/dev/null || echo 0)
                local_time=$(git log -1 --format="%at" -- "main:$file" 2>/dev/null || echo 0)
                if [ "$upstream_time" -gt "$local_time" ]; then
                    git checkout --theirs "$file"
                else
                    git checkout --ours "$file"
                fi
                git add "$file"
                ;;
            *)
                warn "Conflicto manual en $file"
                ;;
        esac
    done
    
    git commit -m "Auto-resolve: accept theirs for generic, ours for config"
}

create_pr() {
    # Crear PR automáticamente
    info "Creando PR..."
    cd "$REPO_DIR"
    
    # Verificar que estamos en main y hay cambios
    if [ -n "$(git log origin/main..main)" ]; then
        git push origin main
        
        # Usar gh CLI para crear PR
        gh pr create \
            --title "Sync: $(date '+%Y-%m-%d')" \
            --body "Sincronización automática con upstream" \
            --base main \
            || warn "No se pudo crear PR (verificar gh CLI)"
    else
        info "No hay cambios para hacer PR"
    fi
}

show_diff() {
    info "Diff resumido de cambios upstream..."
    cd "$REPO_DIR"
    
    git log --oneline --graph \
        --decorate \
        --name-only \
        "main..$UPSTREAM_BRANCH" | head -50
}

# === Menú Principal ===
main() {
    echo ""
    echo "╔════════════════════════════════════════════════╗"
    echo "║         Hermes Fork — Git Sync Tool           ║"
    echo "╠════════════════════════════════════════════════╣"
    echo "║  1) Fetch + Status                            ║"
    echo "║  2) Ver cambios de upstream (preview)         ║"
    echo "║  3) Merge upstream (merge strategy)            ║"
    echo "║  4) Rebase sobre upstream                     ║"
    echo "║  5) Merge selectivo por directorio             ║"
    echo "║  6) Auto-resolve conflictos                    ║"
    echo "║  7) Crear PR con cambios                      ║"
    echo "║  8) Salir                                     ║"
    echo "╚════════════════════════════════════════════════╝"
    echo ""
    read -p "Selecciona una opción [1-8]: " choice
    
    case "$choice" in
        1) 
            fetch_upstream
            get_upstream_changes
            ;;
        2)
            fetch_upstream
            show_diff
            ;;
        3)
            fetch_upstream
            if check_status; then
                merge_upstream "merge"
                ok "Merge completo"
                create_pr
            fi
            ;;
        4)
            fetch_upstream
            if check_status; then
                merge_upstream "rebase"
                ok "Rebase completo"
                create_pr
            fi
            ;;
        5)
            fetch_upstream
            sync选择性
            ;;
        6)
            auto_resolve
            ;;
        7)
            create_pr
            ;;
        8)
            info "Saliendo..."
            exit 0
            ;;
        *)
            error "Opción inválida"
            ;;
    esac
}

# === Flags de CLI ===
while getopts "hvmr" opt; do
    case "$opt" in
        h) echo "Usage: $0 [-h] [-v] [-m] [-r]"
            echo "  -h  Help"
            echo "  -v  Verbose"
            echo "  -m  Auto-merge (no interactivo)"
            echo "  -r  Auto-rebase (no interactivo)"
            exit 0 ;;
        v) set -v ;;
        m) AUTO_MERGE=1 ;;
        r) AUTO_REBASE=1 ;;
    esac
done

main
```

### 3.1 Hacer el script ejecutable

```bash
chmod +x scripts/git-sync.sh
```

---

## §4. Automatización con Cron

### 4.1 Script de sync automático (sin interactivo)

```bash
#!/bin/bash
# scripts/git-sync-auto.sh
# Se ejecuta via cron — solo hace fetch y log

set -e

REPO_DIR="$HOME/hermes-fork"
cd "$REPO_DIR"

LOG="$REPO_DIR/.git/auto-sync.log"
MARKER="$REPO_DIR/.git/last-sync"

log() { echo "[$(date '+%Y-%m-%d %H:%M')] $1" >> "$LOG"; }

# Solo ejecutar si han pasado 6 horas desde el último sync
if [ -f "$MARKER" ]; then
    LAST=$(cat "$MARKER")
    NOW=$(date +%s)
    DIFF=$((NOW - LAST))
    if [ "$DIFF" -lt 21600 ]; then  # 6 horas
        exit 0
    fi
fi

log "=== Starting auto sync ==="

# Fetch
git fetch upstream >> "$LOG" 2>&1

# Check
COMMITS=$(git rev-list --count upstream/main..main 2>/dev/null || echo 0)
log "Commits behind upstream: $COMMITS"

if [ "$COMMITS" -gt 0 ]; then
    log "New upstream commits available"
    # No auto-merge — solo notificar
    # Para auto-merge descomenta:
    # git checkout main
    # git merge upstream/main -m "Auto-merge $(date)"
    # git push origin main
fi

# Update marker
date +%s > "$MARKER"
log "=== Sync check complete ==="
```

### 4.2 Configurar cron

```bash
# Ejecutar cada hora
crontab -e

# Agregar:
0 * * * * $HOME/hermes-fork/scripts/git-sync-auto.sh >> $HOME/hermes-fork/.git/cron.log 2>&1
```

### 4.3 Notificaciones de cambios

```bash
#!/bin/bash
# scripts/notify-upstream.sh
# Se ejecuta después del sync y notifica a Telegram

BOT_TOKEN="${TELEGRAM_BOT_TOKEN}"
CHAT_ID="${CHAT_ID}"

UPDATES=$(git rev-list --count upstream/main..main)

if [ "$UPDATES" -gt 0 ]; then
    MESSAGE="🔄 *Hermes Fork Update*
    
Hay *$UPDATES* nuevo(s) commit(s) en upstream.
    
¿Quieres que los mergee?"
    
    curl -s -X POST "https://api.telegram.org/bot$BOT_TOKEN/sendMessage" \
        -d "chat_id=$CHAT_ID" \
        -d "text=$MESSAGE" \
        -d "parse_mode=Markdown" \
        > /dev/null
fi
```

---

## §5. Estrategias de Merge — Cuándo Usar Cada Una

| Estrategia | Cuándo | Pros | Contras |
|---|---|---|---|
| **Merge** | Cambios pequeños, no hay conflicto | Historial completo, sin reescribir | Historial puede volverse complejo |
| **Rebase** | Feature branches, trabajo en paralelo | Historial lineal y limpio | Puede reescribir commits públicos |
| **Squash** | Muchos micro-commits de upstream | Historial limpio | Pierde granularidad de commits |
| **Cherry-pick** | Seleccionar commits específicos | Muy selectivo | Puede causar conflictos duplicados |

### 5.1 Recomendación para el fork

```
Para updates regulares de upstream:
  → Rebase (más limpio para tu historial)

Para merge de features propias:
  → Merge (preserva el contexto de tu trabajo)

Para upstream de prueba antes de mergear todo:
  → Cherry-pick de commits específicos
```

---

## §6. Manejo de Conflictos

### 6.1 Prevenir conflictos

```bash
# Rebase frecuente para mantener tu rama cerca de upstream
git rebase upstream/main

# Antes de hacer cambios significativos, actualizar main
git checkout main
git fetch upstream
git merge upstream/main
```

### 6.2 Cuando hay conflictos

```bash
# El rebase/merge se detiene en el primer conflicto
git status  # muestra "unmerged"

# Editar los archivos en conflicto
# git add cuando esté resuelto
git add <resolved-files>

# Continuar rebase
git rebase --continue

# O abortar
git rebase --abort
```

### 6.3 Conflicts comunes y cómo resolverlos

| Archivo | Solución recomendada |
|---|---|
| `gateway/main.py` | Upstream gana (cambios de API) |
| `ui-tui/package.json` | Merge manual (dependencias) |
| `config.yaml` | Mantener local (personalizado) |
| `skills/*` | Upstream gana (nuevas skills) |
| `README.md` | Merge manual (agregar tu sección) |

---

## §7. Hooks de Git para Automatización

### 7.1 Pre-commit: verificar que no hay secretos

```bash
#!/bin/bash
# .git/hooks/pre-commit

# Verificar que no hay API keys en staging
if git diff --cached | grep -E "(sk-[a-zA-Z0-9]{32,}|api_key.*=.*['\"][a-zA-Z0-9]{20,})"; then
    echo "Error: Posible API key detectada en commits"
    exit 1
fi
```

### 7.2 Post-merge: actualizar dependencias

```bash
#!/bin/bash
# .git/hooks/post-merge

# Si package.json cambió, actualizar node_modules
if [ -f package.json ] && [ -f package-lock.json ]; then
    if ! git diff --quiet package-lock.json; then
        echo "package-lock.json changed — running npm install"
        npm install
    fi
fi
```

---

## §8. GitHub Actions para Sync Automático

### 8.1 Workflow de sync

```yaml
# .github/workflows/sync-upstream.yml

name: Sync with Upstream

on:
  schedule:
    # Cada día a las 3am
    - cron: '0 3 * * *'
  workflow_dispatch:  # Permite ejecución manual

jobs:
  sync:
    runs-on: ubuntu-latest
    steps:
      - name: Checkout fork
        uses: actions/checkout@v4
        with:
          fetch-depth: 0
          token: ${{ secrets.GH_TOKEN }}
      
      - name: Configure Git
        run: |
          git config user.name "GitHub Bot"
          git config user.email "bot@reck.dev"
      
      - name: Fetch upstream
        run: |
          git remote add upstream git@github.com:nousresearch/hermes-agent.git
          git fetch upstream --tags
      
      - name: Check if update needed
        id: check
        run: |
          behind=$(git rev-list --count upstream/main..main)
          echo "::set-output name=behind::$behind"
          if [ "$behind" -eq 0 ]; then
            echo "Already up to date"
            exit 0
          fi
      
      - name: Merge upstream
        if: steps.check.outputs.behind != '0'
        run: |
          git checkout main
          git merge upstream/main --no-edit
          git push origin main
      
      - name: Notify on failure
        if: failure()
        run: |
          echo "Sync failed — manual intervention needed"
```

### 8.2 Secrets requeridos

```
GH_TOKEN — GitHub Personal Access Token con acceso al repo
TELEGRAM_BOT_TOKEN — Para enviar notificaciones (opcional)
CHAT_ID — Tu chat ID de Telegram (opcional)
```

---

## §9. Workflow Diario Recomendado

```
┌─────────────────────────────────────────────────────────┐
│                    WORKFLOW DIARIO                       │
├─────────────────────────────────────────────────────────┤
│                                                          │
│  Mañana:                                                │
│  1. git-sync.sh → opción 1 (fetch + status)            │
│  2. Si hay updates, ver preview con opción 2           │
│                                                          │
│  Si quieres actualizar:                                  │
│  3. git checkout -b feature/mi-cambio                  │
│  4. Hacer cambios                                       │
│  5. git commit -m "feat: mi cambio"                    │
│  6. git checkout main                                   │
│  7. git merge upstream/main  (o rebase)                 │
│  8. git merge feature/mi-cambio                         │
│  9. git push origin main                                │
│                                                          │
│  Revisión semanal:                                      │
│  - gh pr status                                        │
│  - Revisar cambios de upstream en detalle              │
│                                                          │
└─────────────────────────────────────────────────────────┘
```

---

## §10. Referencia Rápida de Comandos

```bash
# Setup inicial
git remote add upstream git@github.com:nousresearch/hermes-agent.git

# Fetch upstream
git fetch upstream

# Ver diferencias
git log --oneline upstream/main..main        # commits detrás
git log --oneline main..upstream/main       # commits adelante
git diff upstream/main...main               # diff de cambios

# Sincronizar
git checkout main
git merge upstream/main                      # merge strategy
git rebase upstream/main                    # rebase strategy

# Cherry-pick específico
git cherry-pick <commit-sha>

# Abortar operación
git merge --abort
git rebase --abort

# Continuar después de resolver
git rebase --continue

# Forzar push (CUIDADO)
git push --force-with-lease origin main
```
