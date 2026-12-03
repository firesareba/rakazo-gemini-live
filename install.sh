#!/usr/bin/env bash
# Install the Gemini Live voice provider patch into an existing Rakazo self-host.
# Requirements: a published-images install (docker-compose.images.yml + .env), Docker with the
# Compose plugin, git, and network access to GitHub. No Rakazo source editing required.
set -euo pipefail

FORK_URL="${RAKAZO_FORK_URL:-https://github.com/firesareba/rakazo.git}"
BRANCH="${RAKAZO_BRANCH:-gemini-live-voice}"
APP_IMAGE="${RAKAZO_APP_IMAGE:-ghcr.io/elie222/rakazo/app}"
IMAGE_TAG="${RAKAZO_IMAGE_TAG:-gemini-live-$(date +%Y%m%d%H%M%S)}"

# 1. Locate an existing images-compose install.
RAKAZO_DIR="${RAKAZO_DIR:-}"
if [ -z "$RAKAZO_DIR" ]; then
  for candidate in /opt/rakazo "$HOME/rakazo" /root/rakazo ./rakazo; do
    if [ -f "$candidate/docker-compose.images.yml" ] && [ -f "$candidate/.env" ]; then
      RAKAZO_DIR="$candidate"
      break
    fi
  done
fi
if [ -z "$RAKAZO_DIR" ] || [ ! -f "$RAKAZO_DIR/docker-compose.images.yml" ]; then
  echo "No Rakazo published-images install found." >&2
  echo "Set RAKAZO_DIR to the directory holding docker-compose.images.yml and .env." >&2
  exit 1
fi

echo "Install directory: $RAKAZO_DIR"
echo "Patched image:     $APP_IMAGE:$IMAGE_TAG"

# 2. Fetch the patched source, shallow, from the fork branch.
BUILD_DIR="$RAKAZO_DIR/.rakazo-build"
rm -rf "$BUILD_DIR"
git clone --quiet --depth 1 --branch "$BRANCH" "$FORK_URL" "$BUILD_DIR"

# 3. Build the patched app image locally (no registry push needed).
docker build \
  -f "$BUILD_DIR/infra/compose/Dockerfile" \
  -t "$APP_IMAGE:$IMAGE_TAG" \
  --build-arg GIT_SHA="$(git -C "$BUILD_DIR" rev-parse --short HEAD)" \
  "$BUILD_DIR"

# 4. Point the install at the local image. The previous .env is kept beside it.
cp "$RAKAZO_DIR/.env" "$RAKAZO_DIR/.env.pre-gemini-live"
sed -i'' "s|^RAKAZO_IMAGE_TAG=.*|RAKAZO_IMAGE_TAG=$IMAGE_TAG|" "$RAKAZO_DIR/.env"

# 4b. Make sure the compose file passes the HTTP connector escape through. An existing
# install was written by the upstream installer, so the key may be missing there.
if ! grep -q "MCP_ALLOW_HTTP:" "$RAKAZO_DIR/docker-compose.images.yml"; then
  cp "$RAKAZO_DIR/docker-compose.images.yml" "$RAKAZO_DIR/docker-compose.images.yml.pre-gemini-live"
  python3 - "$RAKAZO_DIR/docker-compose.images.yml" <<'PYEOF'
import sys
path = sys.argv[1]
text = open(path).read()
open(path, "w").write(text.replace(
    "  MCP_ALLOW_PRIVATE_ENDPOINT:\n",
    "  MCP_ALLOW_PRIVATE_ENDPOINT:\n  MCP_ALLOW_HTTP:\n",
    1,
))
PYEOF
fi
if ! grep -q "^MCP_ALLOW_HTTP=" "$RAKAZO_DIR/.env"; then
  echo "MCP_ALLOW_HTTP=true" >> "$RAKAZO_DIR/.env"
  echo "Enabled MCP_ALLOW_HTTP so plain HTTP MCP and connector URLs are accepted."
fi

# 5. Recreate the stack, using local images only for the built tag.
docker compose --env-file "$RAKAZO_DIR/.env" -f "$RAKAZO_DIR/docker-compose.images.yml" \
  up -d --pull never

# 6. Report the gateway's own health verdict.
sleep 8
if curl -fsS http://127.0.0.1:3100/internal/health >/dev/null 2>&1; then
  echo "Rakazo is running the patched image ($APP_IMAGE:$IMAGE_TAG)."
  echo "Voice settings now lists the Gemini Live provider."
else
  echo "The gateway did not report healthy. Inspect: docker compose ... logs api" >&2
  exit 1
fi

rm -rf "$BUILD_DIR"
echo "Done. Add your Google AI Studio key in Rakazo under Voice settings."