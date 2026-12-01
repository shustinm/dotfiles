---
name: aerospace-float
description: >-
  Float an app in AeroSpace by editing aerospace.toml and reloading. Use when
  the user runs /aerospace-float, invokes aerospace-float, or asks to float an
  app so AeroSpace stops tiling its windows/menus/panels.
disable-model-invocation: true
---

# aerospace-float

Float one or more apps in AeroSpace. Argument: app name(s) or bundle ID(s).

## Steps

1. **Resolve bundle ID** (prefer running app):
   ```bash
   aerospace list-apps | rg -i 'AppName'
   osascript -e 'id of app "AppName"'
   ```
   Fail loudly if unresolved.

2. **Edit** `config/aerospace/aerospace.toml` only.

3. **Insert** a float rule after the other float rules, **before** the
   workspace-only rules (first `move-node-to-workspace`-only entry, e.g. kitty).
   There is no tiling catch-all; AeroSpace's dialog heuristic floats dialogs.
   Pattern:
   ```toml
   # <App> — float panels/dialogs; keep native sizes.
   { if = 'test %{app-bundle-id} = <bundle-id>', run = ['layout floating', 'move-node-to-workspace N'] },
   ```
   - Include `move-node-to-workspace N` only if that app already has a workspace rule; otherwise `run = 'layout floating'`.
   - If the app is in a workspace-only OR-group, remove its bundle ID from that group (drop the clause if empty).
   - Do **not** set `check-further-callbacks` on the float rule.
   - Skip if a float rule for that bundle ID already exists; say so and still reload.

4. **Reload** (do not only tell the user):
   ```bash
   aerospace reload-config
   ```

5. **Reply** with bundle ID, whether a workspace move was kept, and that existing windows need reopen or `alt-shift-space` / service-mode `f`.

## Constraints

- Preserve surrounding `on-window-detected` order and comments.
- No true "ignore app" — float is the substitute.
- One app per invocation unless the user lists several.
