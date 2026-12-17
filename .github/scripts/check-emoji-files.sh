#!/usr/bin/env bash
# Checks that each given path is an emoji image at the repo root whose content
# matches its extension. Repo and site files are allowed by path.
# Usage: check-emoji-files.sh <path>...
set -uo pipefail

MAX_PIXELS=128
MAX_BYTES=131072 # Slack's limit for custom emoji
HERE="$(cd "$(dirname "$0")" && pwd)"
failures=0

# Escape workflow command text so a file name can't end the line and inject a command.
escape_data() {
  local v="$1"
  v="${v//%/%25}"
  v="${v//$'\r'/%0D}"
  v="${v//$'\n'/%0A}"
  printf '%s' "$v"
}

# Property values also need ':' and ',' escaped.
escape_prop() {
  local v
  v="$(escape_data "$1")"
  v="${v//:/%3A}"
  v="${v//,/%2C}"
  printf '%s' "$v"
}

report() { # report <path> <message>
  failures=$((failures + 1))
  if [[ -n "${GITHUB_ACTIONS:-}" ]]; then
    printf '::error file=%s::%s\n' "$(escape_prop "$1")" "$(escape_data "$2")"
  else
    printf 'ERROR %s: %s\n' "$1" "$2" >&2
  fi
}

for path in "$@"; do
  case "$path" in
    README.md | LICENSE | .gitignore | CNAME | _config.yml | index.html | .github/* | assets/* | tests/*)
      continue
      ;;
  esac

  if [[ "$path" == */* ]]; then
    report "$path" "Emojis must live at the repo root."
    continue
  fi

  # The site writes names into a script tag, so keep them to plain characters.
  if [[ ! "$path" =~ ^[A-Za-z0-9._-]+$ ]]; then
    report "$path" "Use only letters, digits, dot, dash and underscore in emoji names."
    continue
  fi

  ext=""
  [[ "$path" == *.* ]] && ext="$(printf '%s' "${path##*.}" | tr '[:upper:]' '[:lower:]')"
  case "$ext" in
    png) expected="image/png" ;;
    gif) expected="image/gif" ;;
    jpg | jpeg) expected="image/jpeg" ;;
    webp) expected="image/webp" ;;
    svg) expected="image/svg+xml" ;;
    *)
      report "$path" "Only .png, .gif, .jpg, .jpeg, .webp and .svg files are allowed."
      continue
      ;;
  esac

  bytes="$(wc -c <"$path" | tr -d ' ')"
  if ((bytes > MAX_BYTES)); then
    report "$path" "File is $bytes bytes; the limit is $MAX_BYTES (128 KB). Run .github/scripts/resize-emojis.sh or compress it."
    continue
  fi

  actual="$(file -b --mime-type -- "$path")"

  if [[ "$ext" == "svg" ]]; then
    # file(1) reports some valid SVGs as text, so look for a root <svg> element too.
    if [[ "$actual" != "image/svg+xml" ]] && ! { [[ "$actual" == text/* ]] && grep -qi '<svg[[:space:]>]' -- "$path" && ! grep -qi '<html' -- "$path"; }; then
      report "$path" "Content is $actual, not an SVG image."
      continue
    fi
    if grep -Eqi '<script|javascript:|<foreignobject|[[:space:]]on[a-z]+[[:space:]]*=' -- "$path"; then
      report "$path" "SVG contains script, an event handler, a javascript: URL or foreignObject."
    fi
    continue
  fi

  if [[ "$actual" != "$expected" ]]; then
    hint=""
    case "$actual" in
      image/png) hint=" Rename it to .png." ;;
      image/gif) hint=" Rename it to .gif." ;;
      image/jpeg) hint=" Rename it to .jpg." ;;
      image/webp) hint=" Rename it to .webp." ;;
      image/svg+xml) hint=" Rename it to .svg." ;;
    esac
    report "$path" "Content is $actual but the extension says $expected.$hint"
    continue
  fi

  if ! read -r width height < <(python3 -I "$HERE/image_size.py" "$path"); then
    report "$path" "Could not read the image size."
    continue
  fi
  if ((width > MAX_PIXELS || height > MAX_PIXELS)); then
    report "$path" "Image is ${width}x${height}; it must fit within ${MAX_PIXELS}x${MAX_PIXELS}. Run .github/scripts/resize-emojis.sh."
  fi
done

if ((failures > 0)); then
  printf '%d file(s) failed the emoji check.\n' "$failures" >&2
  exit 1
fi
