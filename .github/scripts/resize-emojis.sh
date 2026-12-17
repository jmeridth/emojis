#!/usr/bin/env bash
# Shrinks emojis to fit within 128x128, keeping aspect ratio. Never upscales.
# macOS only: uses sips for PNG and JPEG, gifsicle for GIF (keeps animation),
# and cwebp for WEBP. Install with: brew install gifsicle webp
# Usage: resize-emojis.sh [file...]   (default: every image at the repo root)
set -euo pipefail

MAX=128
cd "$(git rev-parse --show-toplevel)"

for tool in sips gifsicle cwebp python3; do
  command -v "$tool" >/dev/null || { echo "missing $tool (brew install gifsicle webp)" >&2; exit 1; }
done

if (($# == 0)); then
  files=()
  while IFS= read -r f; do files+=("$f"); done < <(git ls-files | grep -iE '^[^/]+\.(png|gif|jpe?g|webp)$')
  set -- "${files[@]}"
fi

resized=0
for f in "$@"; do
  read -r w h < <(python3 -I .github/scripts/image_size.py "$f")
  ((w <= MAX && h <= MAX)) && continue

  # Fit the longer side to MAX; round the shorter side, minimum 1px.
  if ((w >= h)); then nw=$MAX; nh=$(((h * MAX + w / 2) / w)); else nh=$MAX; nw=$(((w * MAX + h / 2) / h)); fi
  ((nw < 1)) && nw=1
  ((nh < 1)) && nh=1

  case "$(printf '%s' "${f##*.}" | tr '[:upper:]' '[:lower:]')" in
    png | jpg | jpeg) sips --resampleHeightWidth "$nh" "$nw" "$f" >/dev/null ;;
    gif) gifsicle --batch --resize "${nw}x${nh}" --resize-method lanczos3 --colors 256 -O3 "$f" ;;
    webp)
      tmp="$(mktemp -t emoji).webp"
      cwebp -quiet -q 90 -alpha_q 100 -exact -resize "$nw" "$nh" "$f" -o "$tmp"
      mv "$tmp" "$f"
      ;;
  esac
  printf '%s: %sx%s -> %sx%s\n' "$f" "$w" "$h" "$nw" "$nh"
  resized=$((resized + 1))
done

echo "Resized $resized file(s)."
