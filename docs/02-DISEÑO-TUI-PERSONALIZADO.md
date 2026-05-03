# Diseño TUI Personalizado — Skin System

> **Para el agente desarrollador:** este documento define el sistema de personalización visual del TUI Ink. El fork incluye un skin default completamente nuevo y una guía para crear skins adicionales.

---

## §0. CORRECCIÓN — DOS Sistemas de Skins

> ⚠️ **LECTURA OBLIGATORIA ANTES DE CONTINUAR.** Hermes tiene DOS sistemas de skins completamente diferentes. El documento asume el TUI React/Ink, pero Reck actualmente usa el sistema YAML (hermes_cli/skin_engine.py). Ambos están documentados.

### Sistema 1: CLI Skins — ACTIVO AHORA (Python YAML)

Este es el sistema que Reck usa actualmente.

```
~/.hermes/skins/*.yaml          ← Archivos YAML
hermes_cli/skin_engine.py       ← Motor Python
~/.hermes/config.yaml           ← Selección de skin activa
```

**Skin activo de Reck:** `sentry-janitor` (lime green + purple + pink)

**Estructura YAML:**
```yaml
# ~/.hermes/skins/sentry-janitor.yaml
name: sentry-janitor
description: "The Janitor V3.5 — Sentry Dark IDE + Cyberpunk Flamethrower"
colors:
  ui_primary: "#c2ef4e"       # Lime Green
  ui_border: "#362d59"        # Border Purple
  ui_text: "#e5e7eb"          # Light Gray
  ui_accent: "#6a5fc1"        # Sentry Purple
  ui_label: "#dcdcaa"         # Code Yellow
  ui_ok: "#c2ef4e"           # Lime Green
  ui_error: "#fa7faa"         # Pink
  ui_warn: "#ffb287"          # Coral
  prompt: "#c2ef4e"          # Lime Green
  shell_dollar: "#fa7faa"    # Pink
  selection_bg: "#422082"     # Deep Violet
  session_label: "#6a5fc1"    # Sentry Purple
  session_border: "#362d59"   # Border Purple
  completion_menu_bg: "#150f23"
  completion_menu_current_bg: "#362d59"
spinner:
  waiting_faces: ["[▱]", "[▰]", "[▤]", "[▥]", "[▦]"]
  thinking_faces: ["(⚙)", "(!)", "(>_)"]
  thinking_verbs:
    - "incinerating garbage"
    - "auditing logic"
    - "hunting race conditions"
    - "purging cache"
banner:
  border: "▓▒░"
  title_style: "bold"
```

**Cambiar skin:**
```bash
/hermes config set display.skin otra-skin
```

### Sistema 2: TUI Ink — FUTURO (React + Ink TypeScript)

Este sistema está en `hermes-agent/ui-tui/` y se activa con `hermes --tui`. Aún no está en uso por Reck.

**Estructura TypeScript:**
```typescript
// ui-tui/src/skins/custom.ts
export const customSkin: Skin = {
  name: 'custom',
  colors: {
    background: '#0D1117',
    foreground: '#E6EDF3',
    primary: '#58A6FF',
    // ...
  },
  typography: { font: 'JetBrains Mono', size: 14 },
  layout: { sidebarWidth: 32, statusBarHeight: 1 },
  effects: { animations: true, typingIndicator: true }
}
```

**Instalar TUI Ink:**
```bash
cd hermes-agent/ui-tui && npm install && npm run build
hermes --tui  # activa el TUI
```

**Este documento describe principalmente el Sistema 2 (TUI Ink futuro). Para modificaciones del Sistema 1 (activo), ver §2.1.**

---

## §1. Sistema de Skins — Visión General

> El resto de este documento asume el **Sistema 2: TUI Ink (React + Ink TypeScript)**. Solo aplica si planeas desarrollar el TUI Ink para el fork.

El TUI Ink usa un sistema de **skins** (temas visuales) que son archivos TypeScript exportando un objeto `Skin`. Este objeto define:

- **Colores** de todos los elementos de UI
- **Tipografía** (fuente monoespaciada, tamaño)
- **Layout** (ancho de sidebar, altura de status bar)
- **Efectos** (animaciones, indicadores de typing)
- **Estilos de componentes** (burbujas de chat, sidebar, status bar)

### Jerarquía de Componentes

```
┌─────────────────────────────────────────────────────┐
│                    STATUS BAR                        │
│  [platform] [model] [memory] [time]                 │
├────────────┬────────────────────────────────────────┤
│            │                                         │
│  SIDEBAR   │              CHAT AREA                  │
│            │                                         │
│  Sessions  │  ┌─────────────────────────────────┐   │
│  list      │  │ Agent message bubble            │   │
│            │  │ (con avatar, timestamp)          │   │
│  ────────  │  └─────────────────────────────────┘   │
│            │                                         │
│  Model     │         ┌─────────────────────────┐   │
│  status    │         │ User message bubble      │   │
│            │         │ (sin avatar, con hora)    │   │
│            │         └─────────────────────────┘   │
│            │                                         │
├────────────┴────────────────────────────────────────┤
│  INPUT AREA                                        │
│  > Type your message...                            │
└─────────────────────────────────────────────────────┘
```

---

## §2. Colores — ANSI y Hexadecimales

### 2.1 Paleta Base

| Rol | Hex | Uso |
|---|---|---|
| `background` | `#0D1117` | Fondo principal de la terminal |
| `foreground` | `#E6EDF3` | Texto principal |
| `primary` | `#58A6FF` | Acentos, enlaces, highlights |
| `secondary` | `#8B949E` | Texto secundario, timestamps |
| `success` | `#3FB950` | Confirmaciones, status ok |
| `error` | `#F85149` | Errores, estados de peligro |
| `warning` | `#D29922` | Warnings, precaución |
| `muted` | `#484F58` | Elementos deshabilitados |
| `border` | `#30363D` | Bordes de componentes |
| `highlight` | `#1F6FEB` | Hover, selección activa |

### 2.2 Mapa de Colores para Ink/ANSI

```typescript
// ui-tui/src/skins/utils/colors.ts

// Convierte hex a códigos ANSI 256-color para Ink
export function hexToAnsi256(hex: string): string {
  const r = parseInt(hex.slice(1, 3), 16);
  const g = parseInt(hex.slice(3, 5), 16);
  const b = parseInt(hex.slice(5, 7), 16);
  
  // Conversión simple a 256-color
  const ansi = 16 + (36 * Math.round(r / 51)) + (6 * Math.round(g / 51)) + Math.round(b / 51);
  return `\x1b[38;5;${ansi}m`;
}

// Códigos ANSI comunes para referencia
export const ANSI_COLORS = {
  reset: '\x1b[0m',
  bold: '\x1b[1m',
  dim: '\x1b[2m',
  italic: '\x1b[3m',
  
  // Colores de primer plano (256-color)
  black:   '\x1b[38;5;0m',
  red:     '\x1b[38;5;196m',
  green:   '\x1b[38;5;46m',
  yellow:  '\x1b[38;5;226m',
  blue:    '\x1b[38;5;21m',
  magenta: '\x1b[38;5;201m',
  cyan:    '\x1b[38;5;51m',
  white:   '\x1b[38;5;231m',
  
  // Fondos
  bgRed:    '\x1b[48;5;196m',
  bgGreen:  '\x1b[48;5;46m',
  bgBlue:   '\x1b[48;5;21m',
  bgYellow: '\x1b[48;5;226m',
  bgWhite:  '\x1b[48;5;231m',
};
```

---

## §3. Estructura de un Skin

### 3.1 Archivo de Skin Completo

```typescript
// ui-tui/src/skins/custom-janitor.ts

import { Skin, BubbleStyle, StatusItem } from './types';

export const customJanitorSkin: Skin = {
  // === Metadata ===
  name: 'custom-janitor',
  display_name: 'Janitor Dark',
  author: 'reck',
  version: '1.0.0',
  description: 'Skin oscuro con acentos cyan para el agente Janitor',
  
  // === Colores (24-bit vía xterm-256) ===
  colors: {
    background: '#0D1117',
    foreground: '#E6EDF3',
    primary: '#00D9FF',        // ← cyan neón para Janitor
    secondary: '#8B949E',
    success: '#3FB950',
    error: '#F85149',
    warning: '#D29922',
    muted: '#484F58',
    border: '#30363D',
    highlight: '#1F6FEB',
    
    // Colores extra del tema
    accent: '#00D9FF',         // alias para primary
    agentBubble: '#161B22',    // burbuja del agente (más oscura)
    userBubble: '#1F6FEB',     // burbuja del usuario
  },
  
  // === Tipografía ===
  fonts: {
    primary: '',               // vacío = default del sistema
    mono: 'JetBrains Mono',    // preferida si está disponible
    size: 14,
    lineHeight: 1.5,
  },
  
  // === Layout ===
  layout: {
    sidebarWidth: 35,         // caracteres
    statusBarHeight: 1,        // líneas
    messagePadding: 2,         // espacios internos
    borderStyle: 'single',     // 'single' | 'double' | 'rounded' | 'none'
    roundedCorners: false,
    
    // Padding extra para cada componente
    padding: {
      sidebar: { top: 1, right: 1, bottom: 1, left: 1 },
      chat: { top: 0, right: 2, bottom: 0, left: 2 },
      statusBar: { top: 0, right: 1, bottom: 0, left: 1 },
    },
  },
  
  // === Efectos ===
  effects: {
    animations: true,
    typingIndicator: 'dots',    // 'dots' | 'pulse' | 'none'
    fadeMessages: false,
    soundEffects: false,
    
    // Indicadores especiales
    indicators: {
      thinking: '◐',            // cuando el agente está procesando
      error: '✗',
      success: '✓',
      waiting: '…',
    },
  },
  
  // === Componentes ===
  components: {
    // === Burbujas de Chat ===
    chat: {
      // Burbuja del agente (Janitor)
      agentBubble: {
        background: '#161B22',
        foreground: '#E6EDF3',
        prefix: '🛡',           // escudo como avatar de Janitor
        suffix: '',
        padding: { top: 1, right: 3, bottom: 1, left: 3 },
        borderColor: '#00D9FF', // borde con color del tema
        showBorder: true,
      },
      
      // Burbuja del usuario
      userBubble: {
        background: '#1F6FEB',
        foreground: '#FFFFFF',
        prefix: '',
        suffix: '',
        padding: { top: 1, right: 3, bottom: 1, left: 3 },
        showBorder: false,
      },
      
      // Mensaje del sistema
      systemBubble: {
        background: '#21262D',
        foreground: '#8B949E',
        prefix: 'ℹ',
        suffix: '',
        padding: { top: 1, right: 2, bottom: 1, left: 2 },
        borderColor: '#30363D',
        showBorder: true,
        italic: true,
      },
      
      // Configuración general del chat
      showTimestamps: true,
      showAvatars: true,
      timestampFormat: 'HH:mm', // 24h sin segundos
      maxBubbleWidth: 80,      // caracteres máximo
      groupConsecutive: true,  // agrupar mensajes del mismo rol
    },
    
    // === Sidebar ===
    sidebar: {
      showHeader: true,
      headerText: 'SESSIONS',
      showStatus: true,
      showModel: true,
      showMemoryIndicator: true,
      separator: '│',
      
      // Estilos de items de sesión
      sessionItem: {
        activeBackground: '#1F6FEB',
        activeForeground: '#FFFFFF',
        inactiveBackground: 'transparent',
        inactiveForeground: '#8B949E',
        hoverBackground: '#21262D',
      },
      
      // Badge de estado de memoria
      memoryBadge: {
        low: { color: '#D29922', label: '▼' },
        medium: { color: '#3FB950', label: '◆' },
        high: { color: '#00D9FF', label: '●' },
      },
    },
    
    // === Status Bar ===
    statusBar: {
      showBorder: true,
      borderChar: '─',
      
      // Items del status bar (en orden)
      items: [
        { key: 'platform', label: 'CLI', color: 'primary' },
        { key: 'model', label: 'MiniMax-M2.7', color: 'secondary' },
        { key: 'memory', label: 'mem', color: 'success' },
        { key: 'time', label: null, color: 'muted' }, // null = mostrar reloj
      ] as StatusItem[],
      
      // Posición del clock
      clockPosition: 'right',
    },
    
    // === Input ===
    input: {
      prompt: '> ',
      placeholder: 'Escribe tu mensaje...',
      showCharCount: true,
      maxLength: 4000,
      multiline: true,           // permite Shift+Enter para nueva línea
      autoSubmitOnEnter: false, // Enter envía, Ctrl+Enter nueva línea
    },
    
    // === Loading / Thinking ===
    loading: {
      animation: 'dots',        // 'dots' | 'spinner' | 'none'
      text: 'Procesando',
      showModelThinking: true,
    },
    
    // === Errors ===
    error: {
      showIcon: true,
      icon: '✗',
      color: 'error',
      showRetry: true,
    },
    
    // === Empty States ===
    empty: {
      icon: '📭',
      title: 'Sin mensajes',
      subtitle: 'Inicia una conversación',
    },
  },
  
  // === Personalidad (tags que el componente puede leer) ===
  personality: {
    agentEmoji: '🛡',          // emoji del agente en status
    useBorders: true,
    compactMode: false,
  },
};

export default customJanitorSkin;
```

---

## §4. Tipos TypeScript

```typescript
// ui-tui/src/skins/types.ts

export interface BubbleStyle {
  background: string;
  foreground: string;
  prefix: string;
  suffix: string;
  padding: {
    top: number;
    right: number;
    bottom: number;
    left: number;
  };
  borderColor?: string;
  showBorder: boolean;
  italic?: boolean;
}

export interface StatusItem {
  key: string;        // 'platform' | 'model' | 'memory' | 'time'
  label: string | null; // null = usar valor dinámico (ej: time)
  color: string;      // nombre de color del tema
}

export interface LayoutPadding {
  sidebar: { top: number; right: number; bottom: number; left: number };
  chat: { top: number; right: number; bottom: number; left: number };
  statusBar: { top: number; right: number; bottom: number; left: number };
}

export interface Indicators {
  thinking: string;
  error: string;
  success: string;
  waiting: string;
}

export interface MemoryBadge {
  low: { color: string; label: string };
  medium: { color: string; label: string };
  high: { color: string; label: string };
}

export interface SessionItemStyle {
  activeBackground: string;
  activeForeground: string;
  inactiveBackground: string;
  inactiveForeground: string;
  hoverBackground: string;
}

export interface ChatConfig {
  agentBubble: BubbleStyle;
  userBubble: BubbleStyle;
  systemBubble: BubbleStyle;
  showTimestamps: boolean;
  showAvatars: boolean;
  timestampFormat: string;
  maxBubbleWidth: number;
  groupConsecutive: boolean;
}

export interface SidebarConfig {
  showHeader: boolean;
  headerText: string;
  showStatus: boolean;
  showModel: boolean;
  showMemoryIndicator: boolean;
  separator: string;
  sessionItem: SessionItemStyle;
  memoryBadge: MemoryBadge;
}

export interface StatusBarConfig {
  showBorder: boolean;
  borderChar: string;
  items: StatusItem[];
  clockPosition: 'left' | 'right';
}

export interface InputConfig {
  prompt: string;
  placeholder: string;
  showCharCount: boolean;
  maxLength: number;
  multiline: boolean;
  autoSubmitOnEnter: boolean;
}

export interface LoadingConfig {
  animation: 'dots' | 'spinner' | 'none';
  text: string;
  showModelThinking: boolean;
}

export interface ErrorConfig {
  showIcon: boolean;
  icon: string;
  color: string;
  showRetry: boolean;
}

export interface EmptyConfig {
  icon: string;
  title: string;
  subtitle: string;
}

export interface PersonalityTags {
  agentEmoji: string;
  useBorders: boolean;
  compactMode: boolean;
}

export interface EffectsConfig {
  animations: boolean;
  typingIndicator: 'dots' | 'pulse' | 'none';
  fadeMessages: boolean;
  soundEffects: boolean;
  indicators: Indicators;
}

export interface Skin {
  // Metadata
  name: string;
  display_name: string;
  author: string;
  version: string;
  description: string;
  
  // Colores
  colors: {
    background: string;
    foreground: string;
    primary: string;
    secondary: string;
    success: string;
    error: string;
    warning: string;
    muted: string;
    border: string;
    highlight: string;
    [key: string]: string; // permite colores extra
  };
  
  // Tipografía
  fonts: {
    primary: string;
    mono: string;
    size: number;
    lineHeight: number;
  };
  
  // Layout
  layout: {
    sidebarWidth: number;
    statusBarHeight: number;
    messagePadding: number;
    borderStyle: 'single' | 'double' | 'rounded' | 'none';
    roundedCorners: boolean;
    padding: LayoutPadding;
  };
  
  // Efectos
  effects: EffectsConfig;
  
  // Componentes
  components: {
    chat: ChatConfig;
    sidebar: SidebarConfig;
    statusBar: StatusBarConfig;
    input: InputConfig;
    loading: LoadingConfig;
    error: ErrorConfig;
    empty: EmptyConfig;
  };
  
  // Personality tags
  personality: PersonalityTags;
}
```

---

## §5. Cómo Crear un Nuevo Skin

### Paso 1: Copiar el template

```bash
cd ui-tui/src/skins
cp default.ts custom-example.ts
```

### Paso 2: Editar los valores

Cambiar el objeto exportado con los valores deseados. Los campos obligatorios son todos los que aparecen en la interfaz `Skin`.

### Paso 3: Registrar en index.ts

```typescript
// ui-tui/src/skins/index.ts

export { defaultSkin } from './default';
export { customJanitorSkin } from './custom-janitor';
// Agregar aquí:
export { customExampleSkin } from './custom-example';
```

### Paso 4: Exportar el tipo

```typescript
export type { Skin } from './types';
```

### Paso 5: Usar en App.tsx

```typescript
import { customJanitorSkin } from './skins';

function App() {
  return <TUI skin={customJanitorSkin} />;
}
```

---

## §6. Skins Existentes — Referencia

| Skin | Autor | Descripción |
|---|---|---|
| `default` | Hermes Team | Tema oscuro azul (GitHub Dark) |
| `kawaii` | Hermes Team | Rosa/celeste, emojis, estilo amigable |
| `noir` | Hermes Team | Blanco/negro puro, tipografía clásica |
| `cyberpunk` |reck | **Skin personalizado del fork** — neón cyan, bordes brillantes |

### 6.1 Skin kawaii (referencia)

```typescript
export const kawaiiSkin: Skin = {
  name: 'kawaii',
  display_name: 'Kawaii ✨',
  
  colors: {
    background: '#1A1B2E',
    foreground: '#F0E6FA',
    primary: '#FF9ECD',       // rosa
    secondary: '#B8A9C9',
    success: '#A8E6CF',
    error: '#FF6B9D',
    warning: '#FFD93D',
    muted: '#6B5B7A',
    border: '#2D2B4E',
    highlight: '#FF9ECD',
  },
  
  components: {
    chat: {
      agentBubble: {
        background: '#2D2B4E',
        foreground: '#F0E6FA',
        prefix: '🌸',
        suffix: '',
        padding: { top: 1, right: 3, bottom: 1, left: 3 },
        showBorder: false,
      },
      userBubble: {
        background: '#FF9ECD',
        foreground: '#1A1B2E',
        prefix: '',
        suffix: '',
        padding: { top: 1, right: 3, bottom: 1, left: 3 },
        showBorder: false,
      },
      // ...
    },
    // ...
  },
};
```

---

## §7. Animaciones en Terminal

### 7.1 Indicador de Typing

```typescript
// Tres modos disponibles

// modo 'dots' — texto con puntos animados
const typingDots = (() => {
  let i = 0;
  return () => ['⠋', '⠙', '⠹', '⠸', '⠼', '⠴', '⠦', '⠧', '⠇', '⠏'][i++ % 10];
})();

// modo 'pulse' — texto que parpadea
const typingPulse = () => '◐';

// modo 'none' — sin indicador
```

### 7.2 Transiciones de Mensajes

```typescript
// Fade in para nuevos mensajes
const messageFadeIn = {
  opacity: [0, 1],
  duration: 150,
  easing: 'ease-out',
};

// Slide in desde la izquierda (agente)
const agentSlideIn = {
  transform: [{ translateX: [-20, 0] }],
  opacity: [0, 1],
  duration: 200,
  easing: 'ease-out',
};

// Slide in desde la derecha (usuario)
const userSlideIn = {
  transform: [{ translateX: [20, 0] }],
  opacity: [0, 1],
  duration: 200,
  easing: 'ease-out',
};
```

### 7.3 Efectos de Sonido (opcional)

```typescript
// Sound effects — deshabilitados por defecto
// Para habilitar: effects.soundEffects = true

const SOUNDS = {
  message: 'ding.mp3',        // nuevo mensaje
  send: 'send.mp3',           // mensaje enviado
  error: 'error.mp3',          // error
  notification: 'notify.mp3',  // notificación
};
```

---

## §8. Responsive y Adaptive Layout

### 8.1 Breakpoints de Terminal

```typescript
const BREAKPOINTS = {
  compact: 60,   // < 60 caracteres → sidebar colapsada
  normal: 80,     // 60-80 → sidebar estrecha
  wide: 120,      // 80-120 → layout completo
  ultra: 180,     // > 120 → máximo espacio
};

// Ajuste dinámico del layout
function getLayout(terminalWidth: number) {
  if (terminalWidth < BREAKPOINTS.compact) {
    return { sidebarVisible: false, fullscreen: true };
  }
  if (terminalWidth < BREAKPOINTS.normal) {
    return { sidebarVisible: true, sidebarWidth: 25 };
  }
  return { sidebarVisible: true, sidebarWidth: 35 };
}
```

### 8.2 Sidebar Collapsible

```typescript
// Toggle de sidebar con Ctrl+B
const SIDEBAR_SHORTCUT = {
  key: 'b',
  ctrl: true,
  description: 'Toggle sidebar',
};
```

---

## §9. Personalización de Janitor (Identity)

### 9.1 Avatar del Agente

```typescript
// Para Janitor — agente de ciberseguridad
const JANITOR_AVATAR = '🛡';       // escudo
// Alternativas: '🔒', '🛡', '⚔', '🔐'

// Para otros agentes
const KAWAII_AVATAR = '🌸';
const PIRATE_AVATAR = '🏴‍☠';
const CATGIRL_AVATAR = '😺';
```

### 9.2 Colores de Marca

```typescript
// Janitor — Identity de ciberseguridad
const JANITOR_COLORS = {
  primary: '#00D9FF',       // cyan neón
  secondary: '#0A0F1C',     // azul oscuro profundo
  accent: '#00D9FF',
  agentBubble: '#0A0F1C',
};

// Equivalente a nivel de marca personal
const PERSONAL_BRAND = {
  name: 'Janitor',
  tagline: 'Senior Infrastructure & Cybersecurity Agent',
  color: '#00D9FF',
  emoji: '🛡',
};
```

---

## §10. Keyboard Shortcuts

| Atajo | Acción | Contexto |
|---|---|---|
| `Ctrl+B` | Toggle sidebar | Global |
| `Ctrl+C` | Cancelar input | Input |
| `Ctrl+L` | Limpiar pantalla | Global |
| `Ctrl+N` | Nueva sesión | Global |
| `Ctrl+/` | Mostrar ayuda | Global |
| `↑/↓` | Historial de comandos | Input |
| `Tab` | Autocompletar | Input |
| `Shift+Enter` | Nueva línea | Input (multiline) |
| `Escape` | Salir de modo multilínea | Input |

---

## §11. Testing de Skins

### 11.1 Preview interactivo

```bash
cd ui-tui
npm run skin:preview
# Abre un terminal interactivo para probar skins
```

### 11.2 Snapshot tests

```bash
npm run test:skins
# Genera screenshots de cada skin para comparación visual
```
