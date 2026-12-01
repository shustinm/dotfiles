#!/usr/bin/env bash
# alt-enter: focus an existing Rex Beta window, or launch the app if none.
# Never `open -n` — a running instance with a window must be reused.
set -euo pipefail

AS=/opt/homebrew/bin/aerospace
BUNDLE=com.superlogical.rex

id=""
id="$("$AS" list-windows --workspace focused --app-bundle-id "$BUNDLE" --format '%{window-id}' 2>/dev/null | /usr/bin/head -1 || true)"
if [ -z "${id:-}" ]; then
  id="$("$AS" list-windows --monitor all --app-bundle-id "$BUNDLE" --format '%{window-id}' 2>/dev/null | /usr/bin/head -1 || true)"
fi

if [ -n "${id:-}" ]; then
  "$AS" focus --window-id "$id"
  exit 0
fi

/usr/bin/open -a "Rex Beta"
