#!/usr/bin/env bash
# Exports the Godot web build into web/ and adds the hub's pause menu + version badge.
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
menu_css = '<style>:root{--ddgd-menu-left:auto;--ddgd-menu-right:8px;--ddgd-menu-top:4px}</style><script src="/ddgd-menu.js"></script>'
import json
m = json.load(open("ddgd.json"))
og = ('<meta property="og:type" content="website"><meta property="og:site_name" content="Dan Does Gamedev">'
      '<meta property="og:title" content="%s"><meta property="og:description" content="%s">'
      '<meta property="og:url" content="https://dandoesgamedev.github.io/debugger.io/">'
      '<meta property="og:image" content="https://dandoesgamedev.github.io/debugger.io/og.jpg">'
      '<meta name="twitter:card" content="summary_large_image">') % (m["title"], m["detail"].replace('"', "&quot;"))
h = h.replace("</head>", og + menu_css + "</head>", 1)
h = h.replace("</body>", '<script>window.DDGDMenu?.setup({ playing: () => true, title: { text: "Debugger", blurb: "Place conditions, run the machine, get every bug home." } });</script><script src="/ddgd-version.js" defer></script></body>', 1)
p.write_text(h)
PY
cp ddgd.json og.jpg web/
echo "web/ built: $(du -sh web | cut -f1)"
