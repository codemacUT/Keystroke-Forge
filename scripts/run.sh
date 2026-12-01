#!/bin/bash
set -e

SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
ROOT_DIR="$( cd "$SCRIPT_DIR/.." && pwd )"

killall "Keystroke Forge" 2>/dev/null || true
open "$ROOT_DIR/Keystroke Forge.app"
echo "==> Keystroke Forge launched."
