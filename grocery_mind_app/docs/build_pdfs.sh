#!/usr/bin/env bash
# Builds docs/pdf/*.pdf from the Markdown files in docs/.
# Needs: pandoc and Google Chrome (or Chromium).
#   bash docs/build_pdfs.sh
set -euo pipefail
cd "$(dirname "$0")"
CHROME="${CHROME:-$(command -v google-chrome || command -v chromium || command -v chromium-browser)}"
mkdir -p pdf
for md in HOW_IT_WORKS.md PROJECT_STRUCTURE.md EVAL_REPORT.md USER_GUIDE.md LICENCES.md; do
  [ -f "$md" ] || continue
  name="${md%.md}"
  pandoc "$md" -s --toc --toc-depth=2 --css=style.css \
    --metadata pagetitle="$name" -o "_$name.html"
  "$CHROME" --headless=new --disable-gpu --no-pdf-header-footer --allow-file-access-from-files \
    --print-to-pdf="pdf/$name.pdf" "file://$PWD/_$name.html" 2>/dev/null
  rm -f "_$name.html"
  echo "pdf/$name.pdf"
done
