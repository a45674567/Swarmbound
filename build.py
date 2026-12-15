"""Build a self-contained local copy of Swarmbound. Uses only Python's standard library."""
import base64
import json
import re
from pathlib import Path

root = Path(__file__).resolve().parent

def read(path):
    return (root / path).read_text(encoding="utf-8")

def data(path):
    content = (root / path).read_bytes()
    kind = "font/ttf" if path.endswith(".ttf") else "image/webp"
    return "data:" + kind + ";base64," + base64.b64encode(content).decode("ascii")

html = read("index.html")
html = html.replace('<link rel="stylesheet" href="style.css">', '<style>' + read("style.css") + '</style>')
html = re.sub(r'assets/[a-z]+\.(?:ttf|webp)', lambda match: data(match.group()), html)
assets = {p.stem: data(str(p.relative_to(root))) for p in (root / "assets").glob("*.webp")
          if p.stem not in {"hero", "logo"}}

def inline(match):
    source = read(match.group(1))
    if match.group(1) == "app.js":
        source = source.replace("'assets/'+key+'.webp'", "embedded[key]")
        source = "const embedded=" + json.dumps(assets) + "\n" + source
    return "<script>\n" + source + "\n</script>"

html = re.sub(r'<script src="([^"]+)"></script>', inline, html)
for license_file in ("assets/Nunito-OFL.txt", "assets/Lilita-OFL.txt", "vendor/THREE-LICENSE.txt"):
    html = html.replace("</body>", "<!--\n" + read(license_file) + "\n-->\n</body>")
dest = root / "Swarmbound.html"
dest.write_text(html, encoding="utf-8")
print(f"Built {dest.name} ({dest.stat().st_size:,} bytes)")
