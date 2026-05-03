# Hermes Fork — Git Workflow

> **Para el agente desarrollador:** este documento describe el flujo de trabajo git del fork, incluyendo cómo estructurar ramas, cómo hacer commits, y cómo mantener el fork sincronizado con upstream.

---

## §1. Modelo de Ramas

```
upstream/main ──────────────────────────────────────────►
                                                          \
                                                           ▼
                                                        (fetch/merge)
                                                          
origin/main    ──── A ──── B ──── C ──── D ──── E ──── F
                      │       │       │       │
                      │       │       │       └── feature/mi-fork-feature
                      │       │       │
                      │       │       └── feature/tui-custom
                      │       │
                      │       └── feature/janitor-identity
                      │
                      └── (commits iniciales del fork)
```

### Estructura de Ramas

| Rama | Propósito | merge/push |
|---|---|---|
| `main` | Rama estable del fork | PR only |
| `upstream-sync` | Para sincronizar cambios de upstream | rebase only |
| `feature/*` | Features propias del fork | PR to main |
| `hotfix/*` | Correcciones urgentes | PR to main |

---

## §2. Convenciones de Commits

### Formato

```
<tipo>(<alcance>): <descripción>

[opcional: cuerpo con más detalle]

[opcional: pie con notas]
```

### Tipos

| Tipo | Uso |
|---|---|
| `feat` | Nueva funcionalidad |
| `fix` | Corrección de bug |
| `docs` | Solo documentación |
| `style` | Formato, indentación (sin cambio de lógica) |
| `refactor` | Refactorización sin cambio de funcionalidad |
| `perf` | Mejoras de rendimiento |
| `test` | Agregar tests |
| `chore` | Mantenimiento general (deps, configs) |
| `sync` | Sincronización con upstream |

### Ejemplos

```bash
# Feature nueva
feat(junior): agregar personalidad hacker-ético

# Corrección
fix(tui): corregir animación de typing en skin noir

# Documentación
docs(api): actualizar endpoint /v1/memory/search

# Sync con upstream
sync: merge upstream/main (mejoras gateway)
```

---

## §3. Flujo de Trabajo

### 3.1 Setup Inicial

```bash
# Clonar tu fork
git clone git@github.com:reck/hermes-fork.git
cd hermes-fork

# Agregar upstream
git remote add upstream git@github.com:nousresearch/hermes-agent.git

# Verificar
git remote -v
# origin    git@github.com:reck/hermes-fork.git (fetch)
# origin    git@github.com:reck/hermes-fork.git (push)
# upstream  git@github.com:nousresearch/hermes-agent.git (fetch)
```

### 3.2 Trabajar en una Feature

```bash
# 1. Asegurar que main está actualizado
git checkout main
git fetch upstream
git merge upstream/main

# 2. Crear rama de feature
git checkout -b feature/mi-nueva-feature

# 3. Trabajar...
git add .
git commit -m "feat: descripción de lo que hice"

# 4. Push
git push origin feature/mi-nueva-feature

# 5. Crear PR en GitHub
gh pr create --title "feat: mi nueva feature" --body "Descripción..."
```

### 3.3 Sincronizar Main con Upstream

```bash
# Opción A: Merge (conserva historial de upstream)
git checkout main
git fetch upstream
git merge upstream/main

# Opción B: Rebase (historial lineal)
git checkout main
git fetch upstream
git rebase upstream/main

# Push
git push origin main
```

---

## §4. git-sync.sh — Guía de Uso

### Uso Interactivo

```bash
./scripts/git-sync.sh
# Muestra menú:
#  1) Fetch + Status
#  2) Ver cambios upstream (preview)
#  3) Merge upstream (estrategia: merge)
#  4) Rebase sobre upstream
#  5) Sync directorio específico
#  6) Salir
```

### Uso No Interactivo

```bash
# Solo fetch y status
./scripts/git-sync.sh -f

# Con verbose
./scripts/git-sync.sh -v
```

---

## §5. Resolución de Conflictos

### 5.1 Cuando Ocurre

Los conflictos ocurren cuando:
- Upstream cambió una línea que también cambiaste tú
- Se eliminó un archivo que modificaste
- Cambiaste la estructura de un directorio que upstream también cambió

### 5.2 Cómo Resolver

```bash
# 1. Ejecutar merge/rebase
git merge upstream/main
# O
git rebase upstream/main

# 2. Git marca los archivos en conflicto
git status
# Unmerged files:
#   gateway/main.py
#   ui-tui/package.json

# 3. Editar cada archivo en conflicto
# Buscar los marcadores:
# <<<<<<< HEAD
# tu código
# =======
# código de upstream
# >>>>>>> upstream/main

# 4. Decidir qué código mantener (o combinar)
# Editar, eliminar marcadores

# 5. git add
git add gateway/main.py ui-tui/package.json

# 6. Continuar
git merge --continue
# O
git rebase --continue

# 7. Push
git push origin main
```

### 5.3 Estrategias de Resolución Automática

El script `git-sync.sh` incluye resolución automática para:

| Archivo | Estrategia |
|---|---|
| `gateway/main.py` | Upstream gana (API changes) |
| `config.yaml` | Local gana (personalizado) |
| `skills/*.md` | Upstream gana (nuevas skills) |
| `docs/*.md` | Más reciente gana |

---

## §6. Etiquetado de Versiones

### Formato

```
v<major>.<minor>.<patch>-<prerelease>+<metadata>
```

### Ejemplos

```bash
# Versión inicial del fork
git tag -a v1.0.0 -m "Fork inicial con personalizaciones"

# Después de sync con upstream
git tag -a v1.1.0 -m "Sync upstream: mejoras de gateway"

# Pre-release
git tag -a v1.2.0-beta.1 -m "Beta con nuevo TUI skin"
```

### Listar y buscar tags

```bash
git tag -l
git tag -l "v1.*"
git log --oneline --tags
```

---

## §7. GitHub Actions

### Workflow de Sync Automático

```yaml
# .github/workflows/sync.yml
name: Sync with Upstream

on:
  schedule:
    - cron: '0 3 * * *'  # Daily at 3am
  workflow_dispatch:

jobs:
  sync:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
        with:
          fetch-depth: 0
          
      - name: Setup Git
        run: |
          git config user.name "GitHub Bot"
          git config user.email "bot@reck.dev"
          git remote add upstream https://github.com/nousresearch/hermes-agent.git
          
      - name: Check if update needed
        id: check
        run: |
          behind=$(git rev-list --count upstream/main..main)
          echo "behind=$behind" >> $GITHUB_OUTPUT
          
      - name: Merge upstream
        if: steps.check.outputs.behind > 0
        run: |
          git checkout main
          git merge upstream/main --no-edit
          git push origin main
```

---

## §8. Workflow Completo de Sincronización

```
┌─────────────────────────────────────────────────────────────┐
│                    WORKFLOW DE SYNC                          │
├─────────────────────────────────────────────────────────────┤
│                                                              │
│  1. FETCH                                                    │
│     git fetch upstream                                        │
│                                                              │
│  2. REVIEW                                                   │
│     git log --oneline upstream/main -10                       │
│     git diff upstream/main..main --stat                       │
│                                                              │
│  3. DECIDE                                                   │
│     ¿Hay cambios críticos? → esperar a siguiente release      │
│     ¿Hay breaking changes? → leer changelog antes de mergear │
│     ¿Cambios menores? → safe to merge                        │
│                                                              │
│  4. MERGE/REBASE                                             │
│     git checkout main                                        │
│     git merge upstream/main                                   │
│     → resolver conflictos si hay                             │
│                                                              │
│  5. TEST                                                     │
│     docker compose build                                      │
│     docker compose up -d                                     │
│     curl http://localhost:18273/health                        │
│                                                              │
│  6. PUSH                                                     │
│     git push origin main                                     │
│                                                              │
│  7. NOTIFY (opcional)                                        │
│     Si hay breaking changes, notificar al usuario            │
│                                                              │
└─────────────────────────────────────────────────────────────┘
```

---

## §9. Comandos de Referencia Rápida

```bash
# Setup
git remote add upstream git@github.com:nousresearch/hermes-agent.git
git remote -v

# Actualizar
git fetch upstream
git checkout main
git merge upstream/main

# Rama feature
git checkout -b feature/nombre
git add .
git commit -m "tipo: descripción"
git push origin feature/nombre

# Tags
git tag -a v1.0.0 -m "mensaje"
git push origin v1.0.0

# Logs
git log --oneline --graph --all
git log upstream/main --oneline -10

# Diff
git diff upstream/main..main
git diff upstream/main --stat

# Stash (guardar cambios temporales)
git stash
git stash pop

# Reset (cuidado)
git reset --hard HEAD~1
git reset --hard upstream/main
```
