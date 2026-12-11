# Design reference: Mercury-inspired theme

Captured 2026-12-10 from https://mercury.com (Firecrawl scrape: branding, markdown,
full-page screenshot 1920×12874, light colour scheme). This is a *likeness* for a
hobby page, not Mercury branding: no logo, name or assets are reused.

## Evidence

| Token | Value | Source |
|---|---|---|
| Primary / link | `#5266EB` (accent `#4D68EB`) | branding.colors, buttonPrimary |
| Soft secondary surface | `#EBF0FA` | branding.colors.secondary |
| Light text on dark / page tint | `#EDEDF3` | branding.colors |
| Secondary button | bg `#EFF0F5`, border `#E2E3ED`, radius 40px | branding.components |
| Primary button | bg `#5266EB`, white text, radius 32px, no shadow | branding.components |
| Dark chrome | `#171721` | `<meta name="theme-color">` |
| Fonts | Arcadia (body), Arcadia Display (headings) | branding.fonts (proprietary) |
| Type scale | h1 120px, h2 48px, body 14px | branding.typography |
| Spacing | 4px base unit | branding.spacing |

Observed in the screenshot (visual estimates, not exact CSS): near-white
blue-tinted page background, medium-weight sans headings with tight tracking,
small grey body copy, hairline dividers between list items, rounded media cards
(~8px) with soft slate-to-ice-blue gradients (approx `#3A3D4C` → `#D3E1E8`), no
drop shadows, lots of whitespace. The top hero is a dark video that rendered blank
in the capture, so its exact treatment is **unresolved**. The dark hero here is
based on the `#171721` theme colour.

## Implementation choices for this project

- Fonts: Arcadia is not freely available, so **Instrument Sans** stands in for both
  headings (weight 500, tight tracking) and body, as one family. (Inter was tried
  first and dropped as overused.) JetBrains Mono is used only for code.
- Hero: `#171721` with faint periwinkle/ice radial glows; text `#EDEDF3`.
- Court: slate gradient (`#3A3F55` → `#59627E`) on a `#1E1F2B` free zone, with white
  hairlines. The setter token is periwinkle, other players are white.
- Faults: Mercury has no red in its palette, so a soft coral `#F0626A` is added.
- Buttons and the toggle are pills (radius 999px). Primary is `#5266EB`; secondary
  is a 1px translucent border on dark backgrounds.
- Source section: `#FBFCFD` background, `#F4F5F9` card, `#E2E3ED` border,
  keywords in `#5266EB`.

## Polish pass (impeccable)

- No eyebrow or kicker label above the hero title.
- Icons are authored inline SVGs (`.ico`, 16px, stroke 1.6, round caps), not Unicode glyphs.
- Court labels stay off the dashed guide lines: zone tags sit up and to the right of each
  token, and "Attack line" sits in the free zone past the right sideline.
- Under 860px a verdict chip is pinned to the bottom right of the court, so you can see the
  result while dragging.
- Buttons shrink slightly when pressed (scale .97, 120ms ease-out), and text selection is
  tinted with the primary colour.
