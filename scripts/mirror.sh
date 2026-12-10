#!/usr/bin/env bash
# Capture the publicly accessible VKF Economic Growth Summit page and its requisites.
set -euo pipefail
cd "$(dirname "$0")/.."
source_url='https://economicgrowth-summit.com/'
staging="$(mktemp -d)"
trap 'rm -rf "$staging"' EXIT
# Fetch the requested page and its directly referenced resources, not other pages.
# Links to external registration services remain external.
wget --page-requisites --convert-links --adjust-extension --span-hosts \
  --no-host-directories --timeout=30 --tries=2 --max-redirect=10 \
  --directory-prefix="$staging" "$source_url" || {
  echo 'Some requests failed; not replacing the previous copy.' >&2
  exit 1
}
test -s "$staging/index.html"
grep -qi 'Economic Growth Summit' "$staging/index.html" || {
  echo 'Unexpected homepage content; refusing to import.' >&2
  exit 1
}
# Never replace an existing copy until the capture succeeds.
mkdir -p docs
# Preserve a pre-existing local copy outside the generated directory.
# A clean checkout of this repository contains only the generated website in docs.
find "$staging" -type f -print
cp -a "$staging/." docs/
touch docs/.nojekyll
echo 'Static capture completed. Inspect docs/index.html and verify assets in a browser.'
