#!/usr/bin/env bash
# Exports the Godot web build into web/ and adds the hub's Quit link + version badge.
# Needs Godot 4.6.1 with matching export templates (single-threaded web export,
# so GitHub Pages works without COOP/COEP headers). Run from anywhere.
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
rm -rf web && mkdir web
"$GODOT" --headless --import >/dev/null 2>&1 || true
"$GODOT" --headless --export-release "Web" web/index.html
python3 - <<'PY'
import re, pathlib
p = pathlib.Path("web/index.html")
h = p.read_text()
quit_css = ("<style>.ddgd-quit{position:fixed;top:4px;right:12px;z-index:10;padding:2px 8px;"
            "border:1px solid #22d3ee;color:#22d3ee;text-decoration:none;border-radius:6px;"
            "background:#070b18cc;font:12px system-ui,sans-serif}</style>")
h = h.replace("</head>", quit_css + "</head>", 1)
h = re.sub(r"(<body[^>]*>)", r'\1<a class="ddgd-quit" href="/">Quit</a>', h, count=1)
h = h.replace("</body>", '<script src="/ddgd-version.js" defer></script></body>', 1)
p.write_text(h)
PY
echo "web/ built: $(du -sh web | cut -f1)"
