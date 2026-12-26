import json
import os
import shutil
import time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BUILD_WEB = os.path.join(ROOT, "build", "web")
LANDING = os.path.join(ROOT, "landing")
DIST = os.path.join(ROOT, "dist")
DIST_APP = os.path.join(DIST, "app")

if not os.path.isdir(BUILD_WEB):
    raise SystemExit("build/web not found. Run flutter build web first.")

# Verify _flutter.loader.load() does NOT pass serviceWorkerSettings
bootstrap_path = os.path.join(BUILD_WEB, "flutter_bootstrap.js")
with open(bootstrap_path, "r", encoding="utf-8") as f:
    bootstrap_tail = f.read().strip()[-120:]
if "_flutter.loader.load();" not in bootstrap_tail:
    raise SystemExit("ERROR: flutter_bootstrap.js must call _flutter.loader.load() without serviceWorkerSettings!")

if os.path.exists(DIST):
    shutil.rmtree(DIST)
os.makedirs(DIST, exist_ok=True)

# Copy static landing, privacy, and terms HTML to dist/
for name in os.listdir(LANDING):
    src = os.path.join(LANDING, name)
    dst = os.path.join(DIST, name)
    if os.path.isfile(src):
        shutil.copy2(src, dst)

# Copy build/web to dist/app/
shutil.copytree(BUILD_WEB, DIST_APP)

# Remove Flutter's generated flutter_service_worker.js if present
fsw = os.path.join(DIST_APP, "flutter_service_worker.js")
if os.path.exists(fsw):
    os.remove(fsw)

# Collect all files under dist/app/ for precaching (excluding sw.js itself)
precache = ["./"]
for dirpath, _, filenames in os.walk(DIST_APP):
    for fn in sorted(filenames):
        if fn == "sw.js":
            continue
        full = os.path.join(dirpath, fn)
        rel = os.path.relpath(full, DIST_APP).replace("\\", "/")
        precache.append(rel)

sw_path = os.path.join(DIST_APP, "sw.js")
with open(sw_path, "r", encoding="utf-8") as f:
    sw_src = f.read()

version = f"tilesave-v{int(time.time())}"
sw_out = sw_src.replace("/*CACHE_VERSION*/", version).replace(
    "/*PRECACHE_URLS*/", json.dumps(precache, indent=2)
)

with open(sw_path, "w", encoding="utf-8") as f:
    f.write(sw_out)

print(f"Assembled dist/ with {len(precache)} precached assets ({version}).")
