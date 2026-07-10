# macOS Luxury UI Redesign Acceptance

## Requirement Summary

Rework the native macOS interface into a cohesive, premium cinema experience while preserving the existing source, browse, detail, playback, favorites, progress, search, filter, and download workflows.

## Scope

- Obsidian-and-champagne visual system with consistent typography, spacing, radii, borders, shadows, and motion.
- Refined app shell, sidebar, library header, featured hero, movie cards, detail page, player chrome, source manager, loading states, and empty states.
- Existing macOS behavior remains intact, including window sizing, sheets, focus, hover, double-click playback, keyboard refresh, and playback-window controls.
- No changes to media API parsing, storage formats, download behavior, or playback routing.

## Test Data Assumptions

- Acceptance uses a user-provided XML source only for local testing.
- No source name, source URL, credentials, or concrete private media details are recorded in this document.
- Network availability and the remote source determine which posters and playback URLs can be exercised.

## Checklist

- [x] `swift build` passes.
- [x] `Scripts/build_app.sh` produces `.build/app/Xvideo.app`.
- [ ] App launches without a crash and renders nonblank content.
- [ ] Empty/loading/content states use the new visual system without clipped text or broken layout.
- [ ] Sidebar navigation, category selection, and source-manager presentation remain functional.
- [ ] A user-configured XML source can be tested, enabled, and used to populate the library.
- [ ] Featured hero, movie rails, grid cards, hover states, and detail preview are visually coherent.
- [ ] Movie detail and player screens preserve source/episode switching and navigation controls.
- [ ] Favorites, continue-watching, search/filter, and refresh entry points remain reachable.
- [ ] Default and minimum window sizes have no obvious overlap or horizontal clipping.
- [ ] Relevant accessibility labels remain visible to macOS accessibility inspection.

## Evidence

- 2026-07-11: `swift build` passed.
- 2026-07-11: `Scripts/build_app.sh` produced `.build/app/Xvideo.app`.
- 2026-07-11: `.build/app/Xvideo.app` launched successfully as a macOS process and quit cleanly.

Full visual click-through with a user-provided XML source remains pending.

## Result

Partial verification passed. Full macOS visual acceptance remains pending.
