#!/usr/bin/env bash
# Smoke test: push an image to the registry, remove it locally, and pull it again.
# Usage: registry/test.sh <image>
set -euo pipefail

image="$1"
container="registry-test-$$"
pushed=""

cleanup() {
  status=$?
  if [ "$status" -ne 0 ]; then docker logs --tail 50 "$container" || true; fi
  docker rm -f "$container" >/dev/null 2>&1 || true
  if [ -n "$pushed" ]; then docker rmi "$pushed" >/dev/null 2>&1 || true; fi
  exit "$status"
}
trap cleanup EXIT

docker run -d --name "$container" -P "$image" >/dev/null
port="$(docker port "$container" 5000/tcp | head -n 1 | sed 's/.*://')"
curl -fsS --retry 20 --retry-delay 1 --retry-all-errors "http://localhost:${port}/v2/" >/dev/null

# the registry image itself is an image that is known to match this platform
pushed="localhost:${port}/smoke-test:1"
docker tag "$image" "$pushed"
docker push "$pushed"
docker rmi "$pushed" >/dev/null
docker pull "$pushed"
curl -fsS "http://localhost:${port}/v2/smoke-test/tags/list" | grep -F '"1"'
echo "registry: ok"
