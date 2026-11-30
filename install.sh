#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PLUGIN_ID="${USER}.kbd-rgb"
PLUGIN_DIR="$HOME/.config/omarchy/plugins/$PLUGIN_ID"
SHELL_JSON="$HOME/.config/omarchy/shell.json"

echo "==> Installing CLI helpers to ~/.local/bin..."
mkdir -p "$HOME/.local/bin"
install -Dm755 "$REPO_DIR/bin/kbd-rgb" "$HOME/.local/bin/kbd-rgb"
install -Dm755 "$REPO_DIR/bin/kbd-rgb-install-system" "$HOME/.local/bin/kbd-rgb-install-system"

echo "==> Installing Omarchy shell plugin ($PLUGIN_ID)..."
mkdir -p "$PLUGIN_DIR/i18n"
sed "s/jdelgadillo\.kbd-rgb/$PLUGIN_ID/g; s/\"author\": \"jdelgadillo\"/\"author\": \"$USER\"/g" \
  "$REPO_DIR/plugin/manifest.json" > "$PLUGIN_DIR/manifest.json"
sed "s/jdelgadillo\.kbd-rgb/$PLUGIN_ID/g" \
  "$REPO_DIR/plugin/Panel.qml" > "$PLUGIN_DIR/Panel.qml"
cp "$REPO_DIR/plugin/i18n/en.json" "$PLUGIN_DIR/i18n/en.json"
cp "$REPO_DIR/plugin/i18n/es.json" "$PLUGIN_DIR/i18n/es.json"

echo "==> Installing Omarchy theme-set and post-boot hooks..."
for hook in theme-set post-boot; do
  HOOK_DIR="$HOME/.config/omarchy/hooks/${hook}.d"
  mkdir -p "$HOOK_DIR"
  cat <<'EOF' > "$HOOK_DIR/50-kbd-rgb"
#!/usr/bin/env bash
set -euo pipefail
exec "$HOME/.local/bin/kbd-rgb" apply
EOF
  chmod +x "$HOOK_DIR/50-kbd-rgb"
done

if [[ -f "$SHELL_JSON" ]]; then
  echo "==> Registering $PLUGIN_ID in ~/.config/omarchy/shell.json..."
  cp "$SHELL_JSON" "${SHELL_JSON}.bak.$(date +%s)"
  python3 - "$SHELL_JSON" "$PLUGIN_ID" <<'PY'
import json
import sys
from pathlib import Path

path = Path(sys.argv[1])
plugin_id = sys.argv[2]
data = json.loads(path.read_text(encoding="utf-8"))
layout = data.setdefault("bar", {}).setdefault("layout", {})
right = layout.setdefault("right", [])

if not any(isinstance(item, dict) and item.get("id") == plugin_id for item in right):
    idx = next((i + 1 for i, item in enumerate(right) if isinstance(item, dict) and item.get("id") == "omarchy.keyboard-layout"), 0)
    right.insert(idx, {"id": plugin_id})
    path.write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8")
PY
fi

if command -v omarchy-shell >/dev/null 2>&1; then
  omarchy-shell shell rescanPlugins >/dev/null 2>&1 || true
fi

if [[ "${1:-}" == "--system" ]]; then
  sudo "$HOME/.local/bin/kbd-rgb-install-system"
else
  echo ""
  echo "User plugin and hooks installed!"
  echo "To enable auto-loading the uniwill-laptop driver and non-root permissions, run once:"
  echo "  sudo ~/.local/bin/kbd-rgb-install-system"
fi
