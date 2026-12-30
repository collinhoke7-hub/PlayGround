#!/usr/bin/env bash
set -euo pipefail
PROJECT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
DIST_DIR="$PROJECT_DIR/dist"
PORT="${PORT:-3000}"
RUNNER_TEMP="${RUNNER_TEMP:-/home/runner/work/_temp}"
DEPLOYMENT_FILE="$RUNNER_TEMP/omgithub-web/deployment-output.json"

cd "$PROJECT_DIR"
[[ "$PORT" =~ ^[0-9]+$ ]] && (( PORT > 0 && PORT < 65536 )) || { echo "Invalid PORT: $PORT" >&2; exit 1; }
/usr/bin/time -p bash -n "$PROJECT_DIR/build.sh"

if [[ -f "$PROJECT_DIR/package.json" ]]; then
  if [[ -f "$PROJECT_DIR/package-lock.json" ]]; then
    /usr/bin/time -p npm ci --no-audit --no-fund
  else
    /usr/bin/time -p npm install --no-audit --no-fund
  fi
  if /usr/bin/time -p node -e 'const p=require(process.argv[1]); process.exit(p.scripts?.build ? 0 : 1)' "$PROJECT_DIR/package.json"; then
    /usr/bin/time -p npm run build
  fi
fi

if [[ ! -s "$DIST_DIR/index.html" || "$PROJECT_DIR/build.sh" -nt "$DIST_DIR/index.html" ]]; then
  /usr/bin/time -p bash "$PROJECT_DIR/build.sh"
fi
[[ -s "$DIST_DIR/index.html" ]] || { echo "Build did not create $DIST_DIR/index.html" >&2; exit 1; }
/usr/bin/time -p node -e 'const fs=require("node:fs"),path=require("node:path");const [project,directory,file]=process.argv.slice(1);fs.mkdirSync(path.dirname(file),{recursive:true});const tmp=file+".tmp";fs.writeFileSync(tmp,JSON.stringify({project,directory}));fs.renameSync(tmp,file)' "$PROJECT_DIR" "$DIST_DIR" "$DEPLOYMENT_FILE"

/usr/bin/time -p node --input-type=module -e '
import { createServer } from "node:http";
import { readFileSync, statSync } from "node:fs";
import { resolve, join, extname } from "node:path";
const root = resolve(process.argv[1]);
const port = Number(process.env.PORT || 3000);
const mime = { ".html":"text/html; charset=utf-8", ".js":"text/javascript; charset=utf-8", ".css":"text/css; charset=utf-8", ".json":"application/json", ".svg":"image/svg+xml", ".png":"image/png", ".jpg":"image/jpeg", ".webp":"image/webp", ".ico":"image/x-icon" };
const server = createServer((req,res) => {
  try {
    const pathname = decodeURIComponent(new URL(req.url, "http://localhost").pathname);
    const requested = resolve(root, "." + pathname);
    if (requested !== root && !requested.startsWith(root + "/")) { res.writeHead(403); res.end("Forbidden"); return; }
    let file = requested;
    try { if (statSync(file).isDirectory()) file = join(file, "index.html"); }
    catch { file = join(root, "index.html"); }
    const content = readFileSync(file);
    res.writeHead(200, { "Content-Type": mime[extname(file)] || "application/octet-stream", "Cache-Control":"no-cache", "Content-Length":content.length });
    res.end(req.method === "HEAD" ? undefined : content);
  } catch { res.writeHead(404); res.end("Not found"); }
});
server.listen(port, "0.0.0.0", () => console.log(`Serving ${root} on http://0.0.0.0:${port}`));
' "$DIST_DIR"
