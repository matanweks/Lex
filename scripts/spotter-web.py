#!/usr/bin/env python3
"""Builds Spotter's in-app page from the design.

Reads Spotter/web-source/spotter.html (the clickable design, a page with an iPhone in it) and
writes Spotter/App/Web/index.html: only the phone's screen, full-screen, laid out around the real
notch and home indicator, with the 3D engine loaded from the app instead of the internet.
"""
import pathlib
import re
import sys

root = pathlib.Path(__file__).resolve().parent.parent
src = root / "Spotter/web-source/spotter.html"
out = root / "Spotter/App/Web/index.html"

html = src.read_text(encoding="utf-8")

# The 3D engine ships inside the app; web fonts aren't needed (iOS has its own).
cdn = "https://cdn.jsdelivr.net/npm/three@0.149.0/build/three.min.js"
if cdn not in html:
    sys.exit("spotter-web.py: the design no longer loads three.js from " + cdn)
html = html.replace(cdn, "three.min.js")
html = re.sub(r'<link rel="(?:preconnect|stylesheet)" href="https://fonts\.(?:googleapis|gstatic)\.com[^>]*>\n?', "", html)

style_end = html.index("</style>") + len("</style>")
head, body = html[:style_end], html[style_end:]

APP_CSS = """<style>
/* In the app: only the phone's screen, edge to edge, around the real status bar and home indicator. */
html,body{height:100%;margin:0;overflow:hidden;background:var(--ph-bg);-webkit-user-select:none;user-select:none;-webkit-tap-highlight-color:transparent}
input{-webkit-user-select:text;user-select:text}
body.app .hero,body.app main,body.app .proto-note,body.app .blobs{display:none!important}
body.app .wrap{max-width:none;padding:0!important;height:100%}
body.app .layout{display:block;height:100%}
body.app .layout>aside{position:static;display:block;height:100%}
body.app .phone{width:100%;max-width:none;height:100%;border-radius:0;padding:0;box-shadow:none;background:transparent}
body.app .screen{border-radius:0}
body.app .island,body.app .home-ind{display:none}
body.app .status{height:env(safe-area-inset-top,44px);padding:0}
body.app .status>*{display:none}
body.app .wk-top.over{top:calc(env(safe-area-inset-top,44px) + 4px)}
body.app .ov-t{top:calc(env(safe-area-inset-top,44px) + 14px)}
body.app .gcirc{top:calc(env(safe-area-inset-top,44px) + 12px)}
body.app .coach-h{padding-top:calc(env(safe-area-inset-top,44px) + 8px)}
body.app .timer-wrap.on-media{padding-top:calc(env(safe-area-inset-top,44px) + 12px)}
body.app .lib-head{top:calc(env(safe-area-inset-top,44px) + 2px)}
body.app .sb{padding-bottom:calc(env(safe-area-inset-bottom,0px) + 112px)}
body.app .tabbar{bottom:calc(env(safe-area-inset-bottom,0px) + 8px)}
body.app .actions{bottom:calc(env(safe-area-inset-bottom,0px) + 10px)}
body.app .listen{bottom:calc(env(safe-area-inset-bottom,0px) + 82px)}
body.app .coach-bottom{padding-bottom:calc(env(safe-area-inset-bottom,0px) + 84px)}
body.app .sheet{bottom:calc(env(safe-area-inset-bottom,0px) + 6px)}
</style>"""

doc = (
    "<!doctype html>\n<html lang=\"en\">\n<head>\n<meta charset=\"utf-8\">\n"
    "<meta name=\"viewport\" content=\"width=device-width,initial-scale=1,maximum-scale=1,user-scalable=no,viewport-fit=cover\">\n"
    "<meta name=\"color-scheme\" content=\"light dark\">\n"
    + head + "\n" + APP_CSS + "\n</head>\n<body class=\"app\">\n" + body + "\n</body>\n</html>\n"
)
out.parent.mkdir(parents=True, exist_ok=True)
out.write_text(doc, encoding="utf-8")
print(f"Wrote {out.relative_to(root)} ({len(doc) // 1024} KB)")
