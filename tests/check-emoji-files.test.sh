#!/usr/bin/env bash
# Tests for .github/scripts/check-emoji-files.sh. Run: bash tests/check-emoji-files.test.sh
set -uo pipefail

SCRIPT="$(cd "$(dirname "$0")/.." && pwd)/.github/scripts/check-emoji-files.sh"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
cd "$WORK" || exit 1

pass=0
fail=0

expect() { # expect <0|1> <description> <files...>
  local want="$1" desc="$2"
  shift 2
  local out code
  out="$(bash "$SCRIPT" "$@" 2>&1)"
  code=$?
  if [[ "$want" == 0 && "$code" == 0 ]] || [[ "$want" == 1 && "$code" != 0 ]]; then
    pass=$((pass + 1))
  else
    fail=$((fail + 1))
    printf 'FAIL: %s (exit %s)\n%s\n' "$desc" "$code" "$out"
  fi
}

# Real image bytes for each type.
printf '\x89PNG\r\n\x1a\n\0\0\0\rIHDR\0\0\0\1\0\0\0\1\x08\x06\0\0\0\x1f\x15\xc4\x89\0\0\0\rIDATx\x9cc\xf8\xff\xff?\0\x05\xfe\x02\xfe\xa7\x35\x81\x84\0\0\0\0IEND\xaeB`\x82' > ok.png
printf 'GIF89a\1\0\1\0\x80\0\0\0\0\0\xff\xff\xff!\xf9\4\1\0\0\0\0,\0\0\0\0\1\0\1\0\0\2\2D\1\0;' > ok.gif
printf '\xff\xd8\xff\xe0\0\x10JFIF\0\1\1\0\0\1\0\1\0\0\xff\xd9' > ok.jpg
cp ok.jpg ok.jpeg
printf 'RIFF\x1a\0\0\0WEBPVP8L\x0d\0\0\0\x2f\0\0\0\x10\x07\x10\x11\x11\x88\x88\xfe\x07\0' > ok.webp
printf '<svg xmlns="http://www.w3.org/2000/svg" width="1" height="1"><rect width="1" height="1"/></svg>\n' > ok.svg
cp ok.png UPPER.PNG
cp ok.png 'has space.png'
cp ok.png 'dupe(1).png'
cp ok.png '<!--x.png'
cp ok.png 'under_score-dash.1.png'
cp ok.png $'line\n::warning::injected.png'

# Bad files.
printf '%%PDF-1.4\n%%EOF\n' > doc.pdf
cp doc.pdf sneaky.png
cp ok.gif gif-named.png
printf 'just text\n' > notes.txt
printf '<svg xmlns="http://www.w3.org/2000/svg"><script>alert(1)</script></svg>\n' > script.svg
printf '<svg xmlns="http://www.w3.org/2000/svg"><rect onload="alert(1)"/></svg>\n' > handler.svg
printf '<svg xmlns="http://www.w3.org/2000/svg"><a href="javascript:alert(1)"><rect/></a></svg>\n' > jsurl.svg
printf '<html><body>hi</body></html>\n' > page.svg
mkdir -p sub && cp ok.png sub/nested.png
cp ok.png noext

expect 0 'no files is a pass'
expect 0 'valid png, gif, jpg, jpeg, webp, svg' ok.png ok.gif ok.jpg ok.jpeg ok.webp ok.svg
expect 0 'uppercase extension' UPPER.PNG
expect 0 'letters, digits, dot, dash and underscore' under_score-dash.1.png
expect 1 'file name with a space is rejected' 'has space.png'
expect 1 'parentheses are rejected' 'dupe(1).png'
expect 1 'html comment opener is rejected' '<!--x.png'
expect 0 'site and repo files are allowed' README.md LICENSE .gitignore CNAME _config.yml index.html assets/app.js tests/x.test.js .github/workflows/x.yaml
expect 1 'pdf is rejected' doc.pdf
expect 1 'pdf renamed to png is rejected' sneaky.png
expect 1 'gif named png is rejected' gif-named.png
expect 1 'text file is rejected' notes.txt
expect 1 'file without extension is rejected' noext
expect 1 'svg with script is rejected' script.svg
expect 1 'svg with event handler is rejected' handler.svg
expect 1 'svg with javascript url is rejected' jsurl.svg
expect 1 'html named svg is rejected' page.svg
expect 1 'image in a subfolder is rejected' sub/nested.png
expect 1 'one bad file fails the batch' ok.png doc.pdf ok.gif

# Annotations must escape newlines so a file name can't inject workflow commands.
out="$(GITHUB_ACTIONS=true bash "$SCRIPT" $'line\n::warning::injected.png' 2>/dev/null)"
if [[ "$out" == *'%0A'* ]] && ! grep -q '^::warning' <<<"$out"; then
  pass=$((pass + 1))
else
  fail=$((fail + 1))
  printf 'FAIL: annotation escaping\n%s\n' "$out"
fi

printf '%s passed, %s failed\n' "$pass" "$fail"
[[ "$fail" == 0 ]]
