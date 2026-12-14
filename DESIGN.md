# MultiScan design system

One set of tokens shared by the laptop dashboard (`vercel/app/dashboard.html`,
`backend/multiscan_api/dashboard.html`) and the Flutter app
(`mobile/lib/theme/ms_theme.dart`). Change a value in all three together.

The visual language follows Portfolio 2027 (`~/Projects/Portfolio 2027`):
a white page, neutral greys, one indigo accent, cards framed like a print on
a board, a blurred sticky header, and one motion curve.

## Character
Calm, precise, dependable. Status color is used only for meaning:
green = verified, amber = needs review, red = retake / destructive.
No gradients, no glow, no uppercase tracked labels. IMEIs are always set in
monospace with tabular figures so digits line up across platforms.

## Color
| Token          | Hex       | Use                                    |
|----------------|-----------|----------------------------------------|
| ink            | `#1B1B1D` | Primary text, dark surfaces, splash    |
| ink-2          | `#6B6B70` | Secondary text                         |
| ink-3          | `#9A9AA0` | Tertiary text, placeholders            |
| canvas         | `#FFFFFF` | Page background                        |
| surface        | `#FFFFFF` | Cards, sheets                          |
| sunken         | `#F6F6F7` | Inset areas, inputs, stat tiles        |
| line           | `#ECECEE` | Hairlines, card rings                  |
| line-strong    | `#DCDCE0` | Input borders                          |
| primary        | `#4F5BFF` | Primary action, focus, links           |
| primary-press  | `#3F4AE6` | Hover / pressed                        |
| primary-soft   | `#EEEFFF` | Secondary button, selected tint        |
| success        | `#15803D` | Verified text/icon                     |
| success-soft   | `#EAF7EF` | Verified background                    |
| available      | `#22C55E` | Live / linked dot (pings)              |
| warning        | `#B45309` | Review text/icon                       |
| warning-soft   | `#FEF3E2` | Review background                      |
| danger         | `#C8322F` | Retake, destructive                    |
| danger-soft    | `#FDECEC` | Retake background                      |

## Type
Web: Mona Sans, with JetBrains Mono for IMEIs and codes (Google Fonts).
Mobile: the system face (SF Pro on iOS) and Menlo for IMEIs. Bundle Mona Sans
and JetBrains Mono as assets to make the match exact.

| Style    | Size / weight / tracking |
|----------|--------------------------|
| display  | 34–40 / 600 / -0.03em    |
| title    | 22 / 600 / -0.01em       |
| headline | 17 / 600                 |
| body     | 15 / 400, line 1.5       |
| label    | 13 / 500                 |
| caption  | 12 / 400                 |
| metric   | 40 / 600 / -0.02em, tabular |

## Shape, depth, motion
Radius: xs 6 · sm 10 · md 16 · lg 26 · pill 999.
Spacing: 4-pt scale (4, 8, 12, 16, 20, 24, 32, 48).
Card: white, 1 px `line` ring, shadow `0 1px 2px rgba(0,0,0,.05), 0 16px 40px -16px rgba(0,0,0,.2)`.
Controls are 44 px tall (56 px for the main mobile action).
Ease: `cubic-bezier(.22, 1, .36, 1)` (fast start, long settle); 400 / 800 ms.
Reveal: fade + 24 px lift, staggered 60 ms. Off under reduced motion.

## Components (same on both)
- **Button**: primary (filled indigo), secondary (indigo-soft), ghost, danger-ghost.
- **Status chip**: pill, soft background + strong text: Verified / Review / Retake.
- **Stat tile**: sunken tile, metric number, label underneath.
- **Live dot**: green dot with a soft ping (session live / laptop linked).
- **Tray figure**: `design/hairline/tray.js`, an isometric line drawing of the
  3 × 5 tray that lifts slots toward the pointer; served as
  `/assets/hairline-tray.js` with `/assets/hairline-kernel.js`.
