#!/usr/bin/env bash
set -euo pipefail

PLUGIN_ID="${USER}.kbd-rgb"
PLUGIN_DIR="$HOME/.config/omarchy/plugins/$PLUGIN_ID"
SHELL_JSON="$HOME/.config/omarchy/shell.json"

echo "==> Removing plugin directory ($PLUGIN_DIR)..."
rm -rf "$PLUGIN_DIR"

echo "==> Removing hooks and CLI helpers..."
rm -f "$HOME/.config/omarchy/hooks/theme-set.d/50-kbd-rgb"
rm -f "$HOME/.config/omarchy/hooks/post-boot.d/50-kbd-rgb"
rm -f "$HOME/.local/bin/kbd-rgb" "$HOME/.local/bin/kbd-rgb-install-system"

if [[ -f "$SHELL_JSON" ]]; then
  cp "$SHELL_JSON" "${SHELL_JSON}.bak.$(date +%s)"
  python3 - "$SHELL_JSON" "$PLUGIN_ID" <<'PY'
import json
import sys
from pathlib import Path

path = Path(sys.argv[1])
plugin_id = sys.argv[2]
data = json.loads(path.read_text(encoding="utf-8"))
layout = data.get("bar", {}).get("layout", {})
for section, items in layout.items():
    if isinstance(items, list):
        layout[section] = [i for i in items if not (isinstance(i, dict) and i.get("id") == plugin_id)]
path.write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8")
PY
fi

if command -v omarchy-shell >/dev/null 2>&1; then
  omarchy-shell shell rescanPlugins >/dev/null 2>&1 || true
fi

echo "==> User files removed."
echo "Note: System driver/udev files (/etc/modules-load.d/uniwill-laptop.conf,"
echo "/etc/modprobe.d/uniwill-laptop.conf, /etc/udev/rules.d/90-uniwill-kbd-backlight.rules)"
echo "were left untouched. Remove them manually with sudo if desired."
