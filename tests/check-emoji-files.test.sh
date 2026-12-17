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
# A real 1x1 JPEG; the size check needs a frame header.
base64 -d > ok.jpg <<<'/9j/4AAQSkZJRgABAQAASABIAAD/4QBMRXhpZgAATU0AKgAAAAgAAYdpAAQAAAABAAAAGgAAAAAAA6ABAAMAAAABAAEAAKACAAQAAAABAAAAAaADAAQAAAABAAAAAQAAAAD/7QA4UGhvdG9zaG9wIDMuMAA4QklNBAQAAAAAAAA4QklNBCUAAAAAABDUHYzZjwCyBOmACZjs+EJ+/8AAEQgAAQABAwEiAAIRAQMRAf/EAB8AAAEFAQEBAQEBAAAAAAAAAAABAgMEBQYHCAkKC//EALUQAAIBAwMCBAMFBQQEAAABfQECAwAEEQUSITFBBhNRYQcicRQygZGhCCNCscEVUtHwJDNicoIJChYXGBkaJSYnKCkqNDU2Nzg5OkNERUZHSElKU1RVVldYWVpjZGVmZ2hpanN0dXZ3eHl6g4SFhoeIiYqSk5SVlpeYmZqio6Slpqeoqaqys7S1tre4ubrCw8TFxsfIycrS09TV1tfY2drh4uPk5ebn6Onq8fLz9PX29/j5+v/EAB8BAAMBAQEBAQEBAQEAAAAAAAABAgMEBQYHCAkKC//EALURAAIBAgQEAwQHBQQEAAECdwABAgMRBAUhMQYSQVEHYXETIjKBCBRCkaGxwQkjM1LwFWJy0QoWJDThJfEXGBkaJicoKSo1Njc4OTpDREVGR0hJSlNUVVZXWFlaY2RlZmdoaWpzdHV2d3h5eoKDhIWGh4iJipKTlJWWl5iZmqKjpKWmp6ipqrKztLW2t7i5usLDxMXGx8jJytLT1NXW19jZ2uLj5OXm5+jp6vLz9PX29/j5+v/bAEMAAgICAgICAwICAwUDAwMFBgUFBQUGCAYGBgYGCAoICAgICAgKCgoKCgoKCgwMDAwMDA4ODg4ODw8PDw8PDw8PD//bAEMBAgICBAQEBwQEBxALCQsQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEP/dAAQAAf/aAAwDAQACEQMRAD8A/fyiiigD/9k=' 2>/dev/null || base64 -D > ok.jpg <<<'/9j/4AAQSkZJRgABAQAASABIAAD/4QBMRXhpZgAATU0AKgAAAAgAAYdpAAQAAAABAAAAGgAAAAAAA6ABAAMAAAABAAEAAKACAAQAAAABAAAAAaADAAQAAAABAAAAAQAAAAD/7QA4UGhvdG9zaG9wIDMuMAA4QklNBAQAAAAAAAA4QklNBCUAAAAAABDUHYzZjwCyBOmACZjs+EJ+/8AAEQgAAQABAwEiAAIRAQMRAf/EAB8AAAEFAQEBAQEBAAAAAAAAAAABAgMEBQYHCAkKC//EALUQAAIBAwMCBAMFBQQEAAABfQECAwAEEQUSITFBBhNRYQcicRQygZGhCCNCscEVUtHwJDNicoIJChYXGBkaJSYnKCkqNDU2Nzg5OkNERUZHSElKU1RVVldYWVpjZGVmZ2hpanN0dXZ3eHl6g4SFhoeIiYqSk5SVlpeYmZqio6Slpqeoqaqys7S1tre4ubrCw8TFxsfIycrS09TV1tfY2drh4uPk5ebn6Onq8fLz9PX29/j5+v/EAB8BAAMBAQEBAQEBAQEAAAAAAAABAgMEBQYHCAkKC//EALURAAIBAgQEAwQHBQQEAAECdwABAgMRBAUhMQYSQVEHYXETIjKBCBRCkaGxwQkjM1LwFWJy0QoWJDThJfEXGBkaJicoKSo1Njc4OTpDREVGR0hJSlNUVVZXWFlaY2RlZmdoaWpzdHV2d3h5eoKDhIWGh4iJipKTlJWWl5iZmqKjpKWmp6ipqrKztLW2t7i5usLDxMXGx8jJytLT1NXW19jZ2uLj5OXm5+jp6vLz9PX29/j5+v/bAEMAAgICAgICAwICAwUDAwMFBgUFBQUGCAYGBgYGCAoICAgICAgKCgoKCgoKCgwMDAwMDA4ODg4ODw8PDw8PDw8PD//bAEMBAgICBAQEBwQEBxALCQsQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEP/dAAQAAf/aAAwDAQACEQMRAD8A/fyiiigD/9k='
cp ok.jpg ok.jpeg
printf 'RIFF\x1a\0\0\0WEBPVP8L\x0d\0\0\0\x2f\0\0\0\x10\x07\x10\x11\x11\x88\x88\xfe\x07\0' > ok.webp
printf '<svg xmlns="http://www.w3.org/2000/svg" width="1" height="1"><rect width="1" height="1"/></svg>\n' > ok.svg
cp ok.png UPPER.PNG
cp ok.png 'has space.png'
cp ok.png 'dupe(1).png'
cp ok.png '<!--x.png'
cp ok.png 'under_score-dash.1.png'
cp ok.png $'line\n::warning::injected.png'

# PNG of a given size, optionally padded past the end so it stays a valid image.
make_png() { # make_png <file> <width> <height> [pad bytes]
  python3 -I - "$@" <<'EOF'
import struct, sys, zlib
path, w, h = sys.argv[1], int(sys.argv[2]), int(sys.argv[3])
pad = int(sys.argv[4]) if len(sys.argv) > 4 else 0
chunk = lambda t, d: struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d) & 0xffffffff)
raw = b''.join(b'\0' + b'\0\0\0\0' * w for _ in range(h))
data = b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, 6, 0, 0, 0)) + chunk(b'IDAT', zlib.compress(raw)) + chunk(b'IEND', b'')
open(path, 'wb').write(data + b'\0' * pad)
EOF
}
make_png max.png 128 128
make_png wide.png 129 10
make_png tall.png 10 129
make_png heavy.png 16 16 131072
make_png justunder.png 16 16 120000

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
expect 0 'exactly 128x128 passes' max.png
expect 1 'wider than 128px is rejected' wide.png
expect 1 'taller than 128px is rejected' tall.png
expect 1 'larger than 128 KB is rejected' heavy.png
expect 0 'just under 128 KB passes' justunder.png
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
