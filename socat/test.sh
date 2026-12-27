#!/usr/bin/env bash
# Smoke test: talk to the Docker engine through socat.
# Usage: socat/test.sh <image>
set -euo pipefail

image="$1"
container="socat-test-$$"

cleanup() {
  status=$?
  if [ "$status" -ne 0 ]; then docker logs --tail 50 "$container" || true; fi
  docker rm -f "$container" >/dev/null 2>&1 || true
  exit "$status"
}
trap cleanup EXIT

docker run -d --name "$container" -p 127.0.0.1::2375 -v /var/run/docker.sock:/var/run/docker.sock "$image" >/dev/null
port="$(docker port "$container" 2375/tcp | head -n 1 | sed 's/.*://')"
test "$(curl -fsS --retry 10 --retry-delay 1 --retry-all-errors "http://localhost:${port}/_ping")" = "OK"
echo "socat: ok"
