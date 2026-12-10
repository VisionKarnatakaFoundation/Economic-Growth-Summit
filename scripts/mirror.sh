#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
source_url='https://economicgrowth-summit.com/'
staging="$(mktemp -d)"
log="$(mktemp)"
trap 'rm -rf "$staging"; rm -f "$log"' EXIT
# A JavaScript template expression is not an actual asset URL.
status=0
wget --page-requisites --convert-links --adjust-extension --span-hosts \
  --no-host-directories --timeout=30 --tries=2 --max-redirect=10 \
  --reject-regex='(\$|%24)(\{|%7[Bb])' \
  --directory-prefix="$staging" "$source_url" >"$log" 2>&1 || status=$?
cat "$log"
test -s "$staging/index.html"
grep -qi 'Economic Growth Summit' "$staging/index.html"
# Some CDN robots.txt endpoints return errors even though their assets are public.
# Allow only those known non-asset errors. Abort for actual asset failures.
python3 - "$log" "$status" "$staging" <<'PY'
import sys, re
from pathlib import Path
from urllib.parse import unquote
log, status, root = sys.argv[1:]
current = ""
failures = []
for line in Path(log).read_text(errors="replace").splitlines():
    match = re.match(r"^--.*?--\s+(https?://\S+)", line)
    if match:
        current = match.group(1)
    if re.search(r"\bERROR\b|unable to resolve|failed:|timed out", line, re.I):
        if not current.endswith("/robots.txt") and not re.search(r"\$\{[^}]+\}", unquote(current)):
            failures.append((current, line))
if failures:
    raise SystemExit("Actual asset download failed: " + repr(failures))
if status != "0" and status != "8":
    raise SystemExit("Unexpected wget exit code: " + status)
# Google Fonts CSS filenames containing literal query delimiters can fail on static hosts.
# Keep the CSS at the same directory depth so relative font links remain valid.
root = Path(root)
page = root / "index.html"
html = page.read_text(encoding="utf-8")
for css in root.glob("css2*.css"):
    if "?" not in css.name and "%3F" not in css.name.upper():
        continue
    target = root / "summit-fonts.css"
    if target.exists():
        raise SystemExit("Multiple font CSS files need separate names")
    def replace_link(m):
        url = unquote(m.group(2)).replace("&amp;", "&")
        return m.group(1) + "summit-fonts.css" + m.group(3) if "css2" in url and "Montserrat" in url else m.group(0)
    updated = re.sub(r'(\bhref\s*=\s*["\x27])([^"\x27]+)(["\x27])', replace_link, html, flags=re.I)
    if updated != html:
        css.rename(target)
        html = updated
page.write_text(html, encoding="utf-8")
PY
# Do not include crawler metadata in the published site.
find "$staging" -name robots.txt -delete
mkdir -p docs
cp -a "$staging/." docs/
touch docs/.nojekyll
echo "Captured $(find docs -type f | wc -l) files. Review website and dynamically loaded resources."
