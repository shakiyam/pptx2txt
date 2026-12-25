#!/bin/bash
set -Eeu -o pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
readonly SCRIPT_DIR
# shellcheck disable=SC1091
. "$SCRIPT_DIR"/colored_echo.sh
# shellcheck disable=SC1091
. "$SCRIPT_DIR"/github_release.sh

if command -v dockerfmt &>/dev/null; then
  DOCKERFMT=dockerfmt
else
  DOCKERFMT="$SCRIPT_DIR"/dockerfmt
  if [[ ! -x "$DOCKERFMT" ]]; then
    echo_warn "Required dependency 'dockerfmt' is missing, download it."
    case $(uname -m) in
      x86_64)
        ARCHITECTURE=amd64-musl
        ;;
      aarch64)
        ARCHITECTURE=arm64
        ;;
      *)
        echo_error "Error: Unsupported architecture: $(uname -m)"
        exit 1
        ;;
    esac
    readonly ARCHITECTURE
    LATEST=$(get_github_latest_release reteps/dockerfmt)
    readonly LATEST
    # Install from a temporary file so that a failed download does not leave an empty executable
    TEMP_FILE=$(mktemp)
    readonly TEMP_FILE
    trap 'rm -f "$TEMP_FILE"' EXIT
    curl -fL# "https://github.com/reteps/dockerfmt/releases/download/${LATEST}/dockerfmt-${LATEST}-linux-${ARCHITECTURE}.tar.gz" \
      | tar xzf - -O dockerfmt >"$TEMP_FILE"
    install -m 755 "$TEMP_FILE" "$DOCKERFMT"
  fi
fi
readonly DOCKERFMT

"$DOCKERFMT" "$@"
