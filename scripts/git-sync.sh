#!/bin/bash
# scripts/git-sync.sh
# Sincroniza el fork de Hermes con upstream de forma automatizada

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
CYAN='\033[0;36m'
NC='\033[0m'

# === Funciones ===
log() {
    echo -e "[$(date '+%Y-%m-%d %H:%M:%S')] $1" | tee -a "$LOG_FILE" 2>/dev/null || echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1"
}

info()  { log "${BLUE}[INFO]${NC} $1"; }
ok()    { log "${GREEN}[OK]${NC}   $1"; }
warn()  { log "${YELLOW}[WARN]${NC} $1"; }
error() { log "${RED}[ERROR]${NC} $1"; }

header() {
    echo ""
    echo -e "${CYAN}╔════════════════════════════════════════════════════╗${NC}"
    echo -e "${CYAN}║         Hermes Fork — Git Sync Tool             ║${NC}"
    echo -e "${CYAN}╚════════════════════════════════════════════════════╝${NC}"
    echo ""
}

fetch_upstream() {
    info "Fetching upstream..."
    cd "$REPO_DIR"
    git fetch "$UPSTREAM_REMOTE" --tags --prune || error "Fetch failed"
    ok "Upstream fetch complete"
}

get_status() {
    info "Checking git status..."
    cd "$REPO_DIR"
    
    # Commits detrás y delante
    COMMITS_BEHIND=$(git rev-list --count "$UPSTREAM_BRANCH..main" 2>/dev/null || echo 0)
    COMMITS_AHEAD=$(git rev-list --count "main..$UPSTREAM_BRANCH" 2>/dev/null || echo 0)
    
    echo ""
    echo "  upstream/main está: $COMMITS_AHEAD commit(s) ADELANTE de main"
    echo "  main está:         $COMMITS_BEHIND commit(s) DETRÁS de upstream"
    echo ""
    
    # Estado de working directory
    if ! git diff --quiet --ignore-submodules; then
        warn "Hay cambios sin commit en el working directory"
        git diff --stat --ignore-submodules | sed 's/^/    /'
    fi
    
    if ! git diff --cached --quiet; then
        warn "Hay cambios staged sin commit"
    fi
    
    # Commits sin pushear
    if [ -n "$(git log origin/main..main 2>/dev/null)" ]; then
        warn "Hay commits sin pushear a origin"
    fi
    
    ok "Check completo"
}

show_upstream_changes() {
    info "Últimos cambios en upstream/main:"
    cd "$REPO_DIR"
    
    echo ""
    git log --oneline "$UPSTREAM_BRANCH" -10 | sed 's/^/    /'
    echo ""
    
    # Files que cambiaron
    info "Archivos modificados en upstream:"
    git diff --name-status "main..$UPSTREAM_BRANCH" | sed 's/^/    /'
    echo ""
}

merge_upstream() {
    local STRATEGY="${1:-merge}"
    
    info "Mergeando upstream ($STRATEGY mode)..."
    cd "$REPO_DIR"
    
    # Verificar que no hay cambios sin commit
    if ! git diff --quiet; then
        warn "Hay cambios sin commit. Guardando stash..."
        git stash push -m "auto-stash-$(date +%s)"
    fi
    
    case "$STRATEGY" in
        merge)
            git merge "$UPSTREAM_BRANCH" -m "Merge upstream/main into main" || {
                warn "Hay conflictos. Resuélvelos manualmente y ejecuta git merge --continue"
                return 1
            }
            ;;
        rebase)
            git rebase "$UPSTREAM_BRANCH" || {
                warn "Hay conflictos. Resuélvelos y ejecuta git rebase --continue"
                return 1
            }
            ;;
    esac
    
    ok "Merge/rebase completo"
    
    # Push
    info "Push a origin..."
    git push origin main
    ok "Push completo"
}

sync_directory() {
    local SUBDIR="$1"
    
    if [ -z "$SUBDIR" ]; then
        echo "Uso: sync_directory <subdir>"
        return 1
    fi
    
    info "Sincronizando directorio: $SUBDIR"
    cd "$REPO_DIR"
    
    # Verificar que existe en upstream
    if ! git ls-tree --name-only "$UPSTREAM_BRANCH" | grep -q "^$SUBDIR$"; then
        error "El directorio '$SUBDIR' no existe en upstream"
        return 1
    fi
    
    # Crear rama temporal
    local TEMP_BRANCH="sync-$SUBDIR-$(date +%Y%m%d%H%M)"
    git checkout -b "$TEMP_BRANCH" "$UPSTREAM_BRANCH"
    
    # Copiar archivos
    git checkout main -- "$SUBDIR" 2>/dev/null || true
    
    # Commit
    git add "$SUBDIR"
    if git diff --cached --quiet; then
        ok "No hay cambios en $SUBDIR"
        git checkout main
        git branch -D "$TEMP_BRANCH"
        return 0
    fi
    
    git commit -m "Sync $SUBDIR from upstream - $(date '+%Y-%m-%d %H:%M')"
    
    # Volver a main y cherry-pick
    git checkout main
    git cherry-pick "$TEMP_BRANCH"
    
    # Limpiar
    git branch -D "$TEMP_BRANCH"
    
    ok "Sync de $SUBDIR completado"
    git push origin main
}

interactive_sync() {
    echo ""
    echo "  Sincronización selectiva por directorio:"
    echo ""
    echo "    1) gateway/     (Core gateway)"
    echo "    2) ui-tui/      (Terminal UI)"
    echo "    3) honcho/       (Honcho stack)"
    echo "    4) skills/       (Skills del agente)"
    echo "    5) docs/         (Documentación)"
    echo "    6) config/       (Configuraciones)"
    echo "    7) Volver al menú principal"
    echo ""
    read -p "    Selecciona una opción [1-7]: " choice
    
    case "$choice" in
        1) sync_directory "gateway" ;;
        2) sync_directory "ui-tui" ;;
        3) sync_directory "honcho" ;;
        4) sync_directory "skills" ;;
        5) sync_directory "docs" ;;
        6) sync_directory "config" ;;
        7) return 0 ;;
        *) error "Opción inválida" ;;
    esac
}

# === Menú Principal ===
main() {
    header
    
    # Verificar que es un repo git
    if [ ! -d "$REPO_DIR/.git" ]; then
        error "No es un repositorio git: $REPO_DIR"
        exit 1
    fi
    
    cd "$REPO_DIR"
    
    # Verificar remote upstream
    if ! git remote get-url "$UPSTREAM_REMOTE" &>/dev/null; then
        error "No existe remote '$UPSTREAM_REMOTE'. Agregar con:"
        echo "    git remote add upstream git@github.com:nousresearch/hermes-agent.git"
        exit 1
    fi
    
    echo " -repo: $REPO_DIR"
    echo "  upstream: $(git remote get-url $UPSTREAM_REMOTE)"
    echo "  branch: $MAIN_BRANCH"
    echo ""
    echo "  ═══════════════════════════════════════════════════════"
    echo "  ║  1) Fetch + Status                                ║"
    echo "  ║  2) Ver cambios upstream (preview)               ║"
    echo "  ║  3) Merge upstream (estrategia: merge)           ║"
    echo "  ║  4) Rebase sobre upstream                        ║"
    echo "  ║  5) Sync directorio específico                   ║"
    echo "  ║  6) Salir                                        ║"
    echo "  ═══════════════════════════════════════════════════════"
    echo ""
    read -p "  Selecciona una opción [1-6]: " choice
    echo ""
    
    case "$choice" in
        1)
            fetch_upstream
            get_status
            ;;
        2)
            fetch_upstream
            show_upstream_changes
            ;;
        3)
            fetch_upstream
            get_status
            echo "ADVERTENCIA: Esto mergeará upstream/main en tu rama main."
            read -p "¿Continuar? [y/N]: " confirm
            if [ "$confirm" = "y" ] || [ "$confirm" = "Y" ]; then
                merge_upstream "merge"
            else
                info "Cancelado"
            fi
            ;;
        4)
            fetch_upstream
            get_status
            echo "ADVERTENCIA: Esto hará rebase de main sobre upstream/main."
            read -p "¿Continuar? [y/N]: " confirm
            if [ "$confirm" = "y" ] || [ "$confirm" = "Y" ]; then
                merge_upstream "rebase"
            else
                info "Cancelado"
            fi
            ;;
        5)
            fetch_upstream
            interactive_sync
            ;;
        6)
            info "Saliendo..."
            exit 0
            ;;
        *)
            error "Opción inválida: $choice"
            exit 1
            ;;
    esac
    
    echo ""
    ok "Operación completada"
}

# === Flags de CLI ===
while getopts "hvf" opt; do
    case "$opt" in
        h)
            echo "Usage: $0 [-h] [-v] [-f]"
            echo "  -h  Help (este mensaje)"
            echo "  -v  Verbose"
            echo "  -f  Auto-fetch sin menú interactivo"
            exit 0
            ;;
        v) set -v ;;
        f)
            # Modo auto-fetch
            cd "$REPO_DIR"
            fetch_upstream
            get_status
            exit 0
            ;;
    esac
done

main
