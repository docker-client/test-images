#!/usr/bin/env bash
# Smoke test: HTTP echo, a scripted connection upgrade, and /cat.
# Usage: echo-server/test.sh <image>
set -euo pipefail
# Git Bash on Windows must not translate paths like /cat
export MSYS_NO_PATHCONV=1

image="$1"
container="echo-server-test-$$"

cleanup() {
  status=$?
  if [ "$status" -ne 0 ]; then docker logs --tail 50 "$container" || true; fi
  docker rm -f "$container" >/dev/null 2>&1 || true
  exit "$status"
}
trap cleanup EXIT

docker run -d --name "$container" -P "$image" >/dev/null
port="$(docker port "$container" 8080/tcp | head -n 1 | sed 's/.*://')"
url="http://localhost:${port}"

curl -fsS --retry 20 --retry-delay 1 --retry-all-errors "$url/" | grep -F "The wind caught it."
test "$(curl -fsS -d "hello" "$url/api/echo")" = "hello"

script='{"actions":[{"type":"response","text":"first"},{"type":"close"}]}'
response="$(curl -sS -i -N --http1.1 --max-time 15 \
  -H "Connection: Upgrade" -H "Upgrade: testproto" -H "Content-Type: application/json" \
  -d "$script" "$url/api/stream" || true)"
echo "$response"
grep -qF "101 Switching Protocols" <<<"$response"
grep -qF "[0] scripted: first" <<<"$response"
grep -qF "[1] scripted: closing connection" <<<"$response"

docker run --rm --entrypoint /cat "$image" /gattaca.txt | grep -F "caught it."
test "$(printf 'from stdin' | docker run --rm -i --entrypoint /cat "$image")" = "from stdin"
echo "echo-server: ok"
