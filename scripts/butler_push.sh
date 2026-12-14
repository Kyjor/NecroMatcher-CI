#!/usr/bin/env bash
# Push one platform build to itch.io. Auth is the BUTLER_API_KEY env var.
set -euo pipefail

if [ -z "${BUTLER_API_KEY:-}" ]; then
  echo "BUTLER_API_KEY is required. Create one at https://itch.io/user/settings/api-keys and add it as a repository secret." >&2
  exit 1
fi

target="${ITCH_TARGET:?ITCH_TARGET is required (user/game)}"
channel="${ITCH_CHANNEL:?ITCH_CHANNEL is required}"
content="${ITCH_CONTENT:?ITCH_CONTENT is required}"

if [ ! -e "$content" ]; then
  echo "itch content not found: $content" >&2
  exit 1
fi

case "$(uname -s)" in
  Linux) broth="linux-amd64" ;;
  Darwin)
    case "$(uname -m)" in
      arm64) broth="darwin-arm64" ;;
      *) broth="darwin-amd64" ;;
    esac
    ;;
  MINGW*|MSYS*|CYGWIN*) broth="windows-amd64" ;;
  *)
    echo "unsupported OS for butler: $(uname -s)" >&2
    exit 1
    ;;
esac

dir="${RUNNER_TEMP:-/tmp}/butler"
mkdir -p "$dir"
version="$(curl -fsSL "https://broth.itch.zone/butler/${broth}/LATEST")"
curl -fsSL -o "$dir/butler.zip" "https://broth.itch.zone/butler/${broth}/${version}/archive/default"
if command -v unzip >/dev/null 2>&1; then
  unzip -q -o "$dir/butler.zip" -d "$dir"
else
  powershell.exe -NoProfile -Command "Expand-Archive -Force -LiteralPath '$(cygpath -w "$dir/butler.zip")' -DestinationPath '$(cygpath -w "$dir")'"
fi

if [ -f "$dir/butler.exe" ]; then
  butler="$dir/butler.exe"
elif [ -f "$dir/butler" ]; then
  chmod +x "$dir/butler"
  butler="$dir/butler"
else
  echo "butler binary missing after install" >&2
  ls -la "$dir" >&2
  exit 1
fi

userversion=""
if [ -f Battler/Project.toml ]; then
  userversion="$(sed -n 's/^version *= *"\([^"]*\)".*/\1/p' Battler/Project.toml | head -n1)"
fi

args=(push "$content" "${target}:${channel}")
if [ -n "$userversion" ]; then
  args+=(--userversion "$userversion")
fi

echo "Pushing ${content} -> ${target}:${channel} (${userversion:-no userversion})"
"$butler" "${args[@]}"
