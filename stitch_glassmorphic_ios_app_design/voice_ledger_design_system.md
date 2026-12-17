---
name: "Prism Glass — AI Voice Ledger"
description: "A Liquid Glass iOS design system pairing pearl-mist prism gradients, frosted pillow cards, and tactile glassmorphic voice controls."
---

## Overview

Prism Glass is a modern iOS Glassmorphism design system built for **AI Voice Ledger** (AI 语音记账). It pairs an airy, luminous pearl-mist canvas with soft lavender, sky-blue, and blush prism gradients, allowing frosted glass cards and specular liquid-glass buttons to feel weightless yet tactile. Designed for one-handed mobile clarity, the system highlights financial figures with crisp geometric numerals and anchors the lower half of the screen around a single, unmistakable glass voice orb.

## Colors

The palette balances a calm pearl-mist neutral ground (`#F8F9FC`) with three distinct semantic hues derived for instant financial scanning:
- **Primary (Cobalt-Violet):** Represents **本月结余 (Balance)**, AI intelligence, and primary interactive states.
- **Secondary (Jade-Emerald):** Represents **本月收入 (Income)** and positive cashflow.
- **Tertiary (Vermilion-Coral):** Represents **本月支出 (Expense)** and outgoing transactions.

Glass surfaces layer translucent white (`rgba(255, 255, 255, 0.58)` to `0.78`) over soft ambient prism washes (`#DFE0FF`, `#FFDAD3`, `#BEFFDC`) with 1px specular white highlights.

```yaml
colors:
  prism-lavender: "#DFE0FF"
  prism-blush: "#FFDAD3"
  prism-mint: "#BEFFDC"
  light:
    primary: "#1F31CE"
    on-primary: "#FFFFFF"
    primary-container: "#3E4FE6"
    on-primary-container: "#DBDDFF"
    secondary: "#006C4A"
    on-secondary: "#FFFFFF"
    secondary-container: "#83F9C2"
    on-secondary-container: "#00734F"
    tertiary: "#961400"
    on-tertiary: "#FFFFFF"
    tertiary-container: "#B92E16"
    on-tertiary-container: "#FFD6CE"
    error: "#BA1A1A"
    on-error: "#FFFFFF"
    error-container: "#FFDAD6"
    on-error-container: "#93000A"
    background: "#F8F9FC"
    on-background: "#191C1E"
    surface: "#F8F9FC"
    surface-dim: "#D9DADD"
    surface-bright: "#FFFFFF"
    surface-container-lowest: "#FFFFFF"
    surface-container-low: "#F2F3F6"
    surface-container: "#EDEEF1"
    surface-container-high: "#E7E8EB"
    surface-container-highest: "#E1E2E5"
    on-surface: "#191C1E"
    surface-variant: "#E2E1F4"
    on-surface-variant: "#454655"
    outline: "#757687"
    outline-variant: "#C5C5D8"
    inverse-surface: "#2E3133"
    inverse-on-surface: "#F0F1F4"
    inverse-primary: "#BDC2FF"
  dark:
    primary: "#BDC2FF"
    on-primary: "#00149F"
    primary-container: "#3E4FE6"
    on-primary-container: "#DBDDFF"
    secondary: "#66DCA7"
    on-secondary: "#003824"
    secondary-container: "#22A474"
    on-secondary-container: "#002114"
    tertiary: "#FFB4A5"
    on-tertiary: "#650A00"
    tertiary-container: "#B92E16"
    on-tertiary-container: "#FFD6CE"
    error: "#FFB4AB"
    on-error: "#690005"
    error-container: "#93000A"
    on-error-container: "#FFDAD6"
    background: "#111416"
    on-background: "#E1E2E5"
    surface: "#111416"
    surface-dim: "#111416"
    surface-bright: "#37393C"
    surface-container-lowest: "#0C0F11"
    surface-container-low: "#191C1E"
    surface-container: "#1D2022"
    surface-container-high: "#282A2D"
    surface-container-highest: "#323537"
    on-surface: "#E1E2E5"
    surface-variant: "#454655"
    on-surface-variant: "#C5C5D8"
    outline: "#8F8FA1"
    outline-variant: "#454655"
    inverse-surface: "#E1E2E5"
    inverse-on-surface: "#2E3133"
    inverse-primary: "#394AE2"
```

## Typography

**Outfit** drives all financial figures, currency totals, and English brand headers with crisp geometric precision and tabular numerals. **Noto Sans SC** handles all Chinese interface labels, categories, and spoken-voice transcripts with clean legibility. **Space Mono** is reserved for timestamps, percentages, and technical metadata.

```yaml
typography:
  display-lg:
    fontFamily: "Outfit"
    fontSize: 40px
    fontWeight: 700
    lineHeight: 46px
    letterSpacing: -0.75px
  display-lg-mobile:
    fontFamily: "Outfit"
    fontSize: 30px
    fontWeight: 700
    lineHeight: 36px
    letterSpacing: -0.5px
  headline-lg:
    fontFamily: "Outfit"
    fontSize: 34px
    fontWeight: 600
    lineHeight: 40px
    letterSpacing: -0.5px
  headline-lg-mobile:
    fontFamily: "Outfit"
    fontSize: 24px
    fontWeight: 600
    lineHeight: 30px
    letterSpacing: -0.25px
  headline-md:
    fontFamily: "Outfit"
    fontSize: 22px
    fontWeight: 600
    lineHeight: 28px
    letterSpacing: -0.2px
  title-lg:
    fontFamily: "Noto Sans SC"
    fontSize: 18px
    fontWeight: 600
    lineHeight: 24px
    letterSpacing: 0px
  title-md:
    fontFamily: "Noto Sans SC"
    fontSize: 15px
    fontWeight: 600
    lineHeight: 20px
    letterSpacing: 0px
  body-md:
    fontFamily: "Noto Sans SC"
    fontSize: 14px
    fontWeight: 400
    lineHeight: 20px
    letterSpacing: 0px
  label-lg:
    fontFamily: "Noto Sans SC"
    fontSize: 14px
    fontWeight: 500
    lineHeight: 18px
    letterSpacing: 0.1px
  label-sm:
    fontFamily: "Noto Sans SC"
    fontSize: 12px
    fontWeight: 500
    lineHeight: 16px
    letterSpacing: 0.2px
  mono-sm:
    fontFamily: "Space Mono"
    fontSize: 11px
    fontWeight: 400
    lineHeight: 14px
    letterSpacing: 0.2px
```

## Layout & Spacing

Designed for a `390px` iOS mobile viewport with airy flagship spacing. Page margins are `20px`, Bento metric cards sit in a 2-column CSS Grid with `12px` gutters, and generous vertical breathing room isolates the lower Liquid Glass voice orb above a floating capsule tab bar.

```yaml
spacing:
  gutter-xs: 4px
  gutter-sm: 8px
  gutter-md: 12px
  gutter-lg: 16px
  gutter-xl: 24px
  section: 32px
  page-margin: 20px
```

## Elevation & Depth

Depth is achieved through **Liquid Glass** layering rather than heavy drop shadows:
- **Glass Cards:** `backdrop-filter: blur(24px) saturate(180%)` over translucent white (`rgba(255, 255, 255, 0.62)`), framed by a crisp `1px` top-left specular border (`rgba(255, 255, 255, 0.85)`) and a soft diffused cobalt-tinted ambient shadow (`0 12px 32px -8px rgba(31, 49, 206, 0.08)`).
- **Liquid Glass Buttons:** Multi-layered inner highlight (`inset 0 1px 1px rgba(255, 255, 255, 0.9), inset 0 -2px 6px rgba(31, 49, 206, 0.08)`), subtle prism refraction rim, and soft elevation lift.
- **Floating Capsule Dock:** Elevated frosted pill (`blur(28px)`) hovering `20px` above the home indicator.

## Shapes

Ultra-soft pillow geometry (`24px`–`28px` radii) gives glass cards a tactile, pebble-like iOS feel, while interactive pills, tab docks, and the central voice orb use full capsule (`9999px`) silhouettes.

```yaml
rounded:
  sm: 8px
  DEFAULT: 16px
  md: 20px
  lg: 24px
  xl: 28px
  2xl: 32px
  full: 9999px
```

## Motion & Micro-interaction

Interactions feel springy and immediate like native iOS Core Haptics. Button presses scale down crisply (`scale(0.96)`), the central voice orb pulses with a calm ambient breath when idle and expands into reactive concentric soundwave rings while held.

```yaml
motion:
  state-change:
    duration: 120ms
    delay: 0ms
    timingFunction: cubic-bezier(0.2, 0.8, 0.2, 1)
  surface-enter:
    duration: 280ms
    delay: 0ms
    timingFunction: cubic-bezier(0.16, 1, 0.3, 1)
  surface-exit:
    duration: 180ms
    delay: 0ms
    timingFunction: cubic-bezier(0.3, 0, 1, 1)
  orb-breathe:
    duration: 2800ms
    delay: 0ms
    timingFunction: ease-in-out
```

## Voice & Content Strategy

- **Tone:** Minimalist, calm, and reassuring. No exclamation-mark hype or financial jargon.
- **Language:** Simplified Chinese for all UI labels (`本月支出`, `本月收入`, `本月结余`, `今日收支`, `按住说话`), paired with the English brand mark `Voice Ledger`.
- **Numbers:** Always prefix with `¥`, format to two decimal places (`¥3,286.50`), and apply `tabular-nums` so figures align cleanly.
- **Feedback:** Immediate, transparent status copy (`正在聆听…`, `AI 解析中…`, `已记录一笔支出`) with a one-tap `撤销` (Undo) action.

## Components

Component implementations live as individual HTML sticker sheet files in
`components/`. Each file contains the canonical, styled HTML components with
`<!-- COMPONENT: name -->` comment markers. Read each file before use.

- **Button** → `@components/button.html` — `button-primary`, `button-icon`, `button-with-icon`
- **Card** → `@components/card.html` — `card-elevated`, `card-action`, `card-interactive`, `card-interactive-2`
- **Tabs** → `@components/tabs.html` — `tabs-horizontal`, `tabs-with-icon`
- **Typography** → `@components/typography.html` — `typography-display`, `typography-body`, `typography-label`
