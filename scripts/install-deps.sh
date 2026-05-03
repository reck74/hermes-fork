#!/bin/bash
# scripts/install-deps.sh
# Instala todas las dependencias para el Hermes Fork

set -euo pipefail

# Colores
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m'

info()  { echo -e "${BLUE}[INFO]${NC} $1"; }
ok()    { echo -e "${GREEN}[OK]${NC}   $1"; }
warn()  { echo -e "${YELLOW}[WARN]${NC} $1"; }
error() { echo -e "${RED}[ERROR]${NC} $1"; exit 1; }

header() {
    echo ""
    echo -e "${CYAN}╔════════════════════════════════════════════════════╗${NC}"
    echo -e "${CYAN}║      Hermes Fork — Dependency Installer          ║${NC}"
    echo -e "${CYAN}╚════════════════════════════════════════════════════╝${NC}"
    echo ""
}

# Detectar SO
detect_os() {
    if [ -f /etc/os-release ]; then
        . /etc/os-release
        OS=$ID
    elif [ -f /etc/lsb-release ]; then
        . /etc/lsb-release
        OS=$DISTRIB_ID
    else
        OS=$(uname -s)
    fi
    
    case "$OS" in
        ubuntu|debian|wsl)
            PKG_MANAGER="apt"
            ;;
        fedora|rhel|centos)
            PKG_MANAGER="dnf"
            ;;
        arch)
            PKG_MANAGER="pacman"
            ;;
        macos|darwin)
            PKG_MANAGER="brew"
            ;;
        *)
            warn "SO no detectado: $OS. Asumiendo Ubuntu/Debian."
            PKG_MANAGER="apt"
            ;;
    esac
    
    info "SO detectado: $OS ($PKG_MANAGER)"
}

# Verificar comando existe
has() {
    command -v "$1" &>/dev/null
}

# Instalar dependencias del sistema
install_system_deps() {
    info "Instalando dependencias del sistema..."
    
    if [ "$PKG_MANAGER" = "apt" ]; then
        sudo apt update
        
        local PACKAGES=(
            git curl wget build-essential
            python3.11 python3.11-venv python3-pip
            docker.io docker-compose
            redis-tools postgresql-client
            jq htop tree
            ca-certificates gnupg lsb-release
        )
        
        sudo apt install -y "${PACKAGES[@]}"
        
        ok "Sistema actualizado"
    elif [ "$PKG_MANAGER" = "dnf" ]; then
        sudo dnf install -y git curl wget gcc python3 python3-pip
        sudo dnf install -y docker docker-compose
    elif [ "$PKG_MANAGER" = "brew" ]; then
        brew install git curl wget python@3.11 docker docker-compose
    fi
}

# Instalar Node.js
install_node() {
    info "Instalando Node.js..."
    
    if has node && has npm; then
        info "Node.js $(node --version) y npm $(npm --version) ya están instalados"
        return 0
    fi
    
    if [ "$PKG_MANAGER" = "apt" ]; then
        # Instalar Node 20.x
        curl -fsSL https://deb.nodesource.com/setup_20.x | sudo -E bash -
        sudo apt install -y nodejs
        
        ok "Node.js $(node --version) instalado"
    elif [ "$PKG_MANAGER" = "brew" ]; then
        brew install node
    fi
}

# Instalar uv (gestor de Python)
install_uv() {
    info "Instalando uv..."
    
    if has uv; then
        info "uv $(uv --version) ya está instalado"
        return 0
    fi
    
    curl -LsSf https://astral.sh/uv/install.sh | sh
    
    # Agregar a PATH si no está
    if ! command -v uv &>/dev/null; then
        export PATH="$HOME/.cargo/bin:$PATH"
        echo 'export PATH="$HOME/.cargo/bin:$PATH"' >> ~/.bashrc
    fi
    
    ok "uv instalado"
}

# Instalar Ollama
install_ollama() {
    info "Instalando Ollama..."
    
    if has ollama; then
        info "Ollama $(ollama --version) ya está instalado"
        return 0
    fi
    
    curl -fsSL https://ollama.com/install.sh | sh
    
    ok "Ollama instalado"
}

# Descargar modelos de Ollama
install_ollama_models() {
    info "Descargando modelos de Ollama (puede tardar)..."
    
    # gemma4:e2b para inference auxiliar
    if ollama list | grep -q "gemma4:e2b"; then
        info "gemma4:e2b ya está descargado"
    else
        info "Descargando gemma4:e2b..."
        ollama pull gemma4:e2b
    fi
    
    # Para desarrollo y testing
    info "Descargando modelos adicionales..."
    # ollama pull llama3.2:3b
    # ollama pull nomic-embed-text  # Para embeddings (si se quiere)
    
    ok "Modelos de Ollama listos"
}

# Configurar Ollama para aceptar conexiones externas
configure_ollama() {
    info "Configurando Ollama..."
    
    # Crear directorio de configuración si no existe
    mkdir -p /etc/systemd/system/ollama.service.d
    
    # Override para escuchar en todas las interfaces (para Docker)
    sudo tee /etc/systemd/system/ollama.service.d/override.conf > /dev/null << 'EOF'
[Service]
Environment="OLLAMA_HOST=0.0.0.0"
EOF
    
    sudo systemctl daemon-reload
    sudo systemctl restart ollama
    
    ok "Ollama configurado"
}

# Verificar Docker
verify_docker() {
    info "Verificando Docker..."
    
    if ! has docker; then
        error "Docker no está instalado"
    fi
    
    if ! docker ps &>/dev/null; then
        warn "Docker daemon no está corriendo"
        warn "Iniciar con: sudo systemctl start docker"
    else
        ok "Docker está corriendo"
        docker --version
    fi
}

# Instalar Docker si no existe
install_docker() {
    info "Instalando Docker..."
    
    if has docker; then
        verify_docker
        return 0
    fi
    
    if [ "$PKG_MANAGER" = "apt" ]; then
        sudo apt install -y docker.io docker-compose
        
        # Agregar usuario al grupo docker
        sudo usermod -aG docker "$USER"
        
        ok "Docker instalado"
        warn "Es posible que necesites cerrar sesión y volver a entrar"
    fi
}

# Verificar versiones
verify_versions() {
    info "Verificando versiones instaladas..."
    
    echo ""
    echo "  ═══════════════════════════════════════"
    echo "  ║  Versiones instaladas:               ║"
    echo "  ═══════════════════════════════════════"
    
    local all_ok=true
    
    for cmd in git node npm python3 docker uv ollama; do
        if has "$cmd"; then
            local ver
            ver=$("$cmd" --version 2>/dev/null | head -1 || echo "installed")
            echo -e "  ${GREEN}✓${NC} $cmd: $ver"
        else
            echo -e "  ${RED}✗${NC} $cmd: no encontrado"
            all_ok=false
        fi
    done
    
    echo "  ═══════════════════════════════════════"
    echo ""
    
    if [ "$all_ok" = false ]; then
        warn "Algunos comandos no están disponibles"
        warn "Cierra sesión y vuelve a entrar, o ejecuta: source ~/.bashrc"
    fi
}

# Mensaje final
show_next_steps() {
    echo ""
    echo -e "${CYAN}╔════════════════════════════════════════════════════════╗${NC}"
    echo -e "${CYAN}║  Instalación completa                                  ║${NC}"
    echo -e "${CYAN}╚════════════════════════════════════════════════════════╝${NC}"
    echo ""
    echo "  Próximos pasos:"
    echo ""
    echo "  1. Configurar variables de entorno:"
    echo "     cp config/.env.example config/.env"
    echo "     nano config/.env"
    echo ""
    echo "  2. Obtener API keys:"
    echo "     - MiniMax: https://platform.minimaxi.com/"
    echo "     - OpenAI:  https://platform.openai.com/"
    echo ""
    echo "  3. Iniciar el stack:"
    echo "     docker compose up -d"
    echo ""
    echo "  4. Verificar:"
    echo "     curl http://localhost:18273/health"
    echo ""
    echo "  5. Sincronizar con upstream:"
    echo "     ./scripts/git-sync.sh"
    echo ""
}

# === Main ===
main() {
    header
    
    detect_os
    
    echo "  ¿Qué quieres instalar?"
    echo ""
    echo "  ═════════════════════════════════════════════════"
    echo "  ║  1) Todo (completo)                        ║"
    echo "  ║  2) Solo sistema base                      ║"
    echo "  ║  3) Solo Python (uv)                       ║"
    echo "  ║  4) Solo Node.js                          ║"
    echo "  ║  5) Solo Ollama + modelos                  ║"
    echo "  ║  6) Solo Docker                           ║"
    echo "  ║  7) Verificar versiones                   ║"
    echo "  ║  8) Salir                                 ║"
    echo "  ═════════════════════════════════════════════════"
    echo ""
    read -p "  Selecciona una opción [1-8]: " choice
    echo ""
    
    case "$choice" in
        1)
            install_system_deps
            install_node
            install_uv
            install_docker
            install_ollama
            install_ollama_models
            configure_ollama
            verify_versions
            show_next_steps
            ;;
        2)
            install_system_deps
            verify_versions
            ;;
        3)
            install_uv
            ;;
        4)
            install_node
            ;;
        5)
            install_ollama
            install_ollama_models
            configure_ollama
            ;;
        6)
            install_docker
            verify_docker
            ;;
        7)
            verify_versions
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

main
