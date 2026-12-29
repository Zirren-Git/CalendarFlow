# CFlow design system (iOS/macOS language)

Single source for the look every screen follows. Phase 2 of the
retheme-and-kmp plan. The Compose Multiplatform rewrite implements this
document, not the Flutter code.

## Surfaces

- Canvas: the design's `canvas` token. Every screen background.
- Card: the design's `card` token, hairline border, no shadow.
  Radius: `plannerCardRadius` (18).
- Hairline: `tokens.hairline`. All separators, borders and outlines.
- Detail radii are allowed for small marks: 2 (accent bar), 4 (inputs,
  small chips), 6 (grid cells), 8 (checkbox, inner card), 24 (large media).
- Vibrant bars: `plannerVibrantLight/Dark` with `plannerVibrancySigma`
  where a bar floats over scrolling content.

## Colour

- Text: `tokens.text`, secondary text `tokens.textMuted`.
- Accent: the design's main colour. Interactive marks, selection washes
  (`plannerWash(accent)`), switches, active segmented segments.
- Secondary: the design's second colour, chips and secondary marks.
- Category colours (mint, peach, sky, lavender, rose, sand) are data
  colours, not theme colours. They stay as they are.
- Red is reserved for destructive actions (dismissible delete, errors).

## Type

- Screen title: large, centred where a page has no app bar.
  `plannerTitleSize` (32), weight 700, letter spacing -0.6.
- Section headers: `titleSmall`, weight 600, `textMuted`, uppercase-style
  spacing is NOT used; sentence case in both languages.
- Body: `bodyMedium`. Hints and metadata: `bodySmall` + `textMuted`.
- Font: PlusJakartaSans everywhere (set in the theme).

## Controls

- Segmented controls: pill shape (`plannerPillRadius`). Selected segment
  gets the accent wash and accent text; unselected gets card background
  and hairline border. Themed globally in `getThemeData`.
- Switches: accent-tinted track when on, card thumb, hairline outline.
  Themed globally in `getThemeData`.
- Buttons: filled accent for the primary action, text buttons for
  secondary. Never two filled buttons in one row.
- Chips: pill radius, wash when selected.

## Motion

- `plannerSpring` for container changes, `plannerPressScale` (0.97) for
  press feedback, `plannerPressDuration`/`plannerSelectionDuration` for
  state changes.

## Spacing

- `plannerSpaceXs` 4, `S` 8, `M` 12, `L` 16, `XL` 24, `XXL` 32.
- Screen padding: `S` to `L`. Card padding: `L`. Section gap: `XL`.
- Settings cards: `settingsCardMargin`/`settingsCardPadding`/`settingsCardTitlePadding`.

## Brightness

Every design has one fixed brightness (`PlannerPalette.brightness`).
Custom designs render light. There is no user-facing dark/light switch.

## Rules

- No hard-coded hex colours in screens; read tokens from
  `plannerColorsOf(context)` or `Theme.of(context)`.
- No hard-coded radii for cards; use `plannerCardRadius`.
- Presentation only: screens never own data, storage or sync rules.
