#!/usr/bin/env bash
set -euo pipefail
PROJECT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
: "${CAPTURE_URL:?Set CAPTURE_URL to the exact preview URL}"
: "${CAPTURE_DIR:?Set CAPTURE_DIR to an absolute evidence directory}"
: "${RUNTIME_DIR:?RUNTIME_DIR must point to the worker runtime}"

/usr/bin/time -p bash -n "$PROJECT_DIR/capture.sh"
/usr/bin/time -p mkdir -p "$CAPTURE_DIR"
/usr/bin/time -p node -e 'const fs=require("node:fs"),path=require("node:path");const [project,dir,url]=process.argv.slice(1);const p=fs.realpathSync(project),d=fs.realpathSync(dir);if(!path.isAbsolute(dir)||d===p||d.startsWith(p+path.sep))throw Error("CAPTURE_DIR must be outside the project source tree");const u=new URL(url);if(!["http:","https:"].includes(u.protocol))throw Error("CAPTURE_URL must use HTTP or HTTPS");' "$PROJECT_DIR" "$CAPTURE_DIR" "$CAPTURE_URL"
[[ -f "$RUNTIME_DIR/scripts/default-capture.mjs" ]] || { echo "Missing browser capture runtime: $RUNTIME_DIR/scripts/default-capture.mjs" >&2; exit 1; }
/usr/bin/time -p env CAPTURE_STRICT=1 CAPTURE_READY_SELECTOR='#app[data-ready="true"]' node "$RUNTIME_DIR/scripts/default-capture.mjs"
