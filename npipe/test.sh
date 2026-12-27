#!/usr/bin/env bash
# Smoke test: extract npipe.exe from the image. On Windows, also send a request through a named pipe.
# Usage: npipe/test.sh <image>
set -euo pipefail
# Git Bash on Windows must not translate paths like /npipe.exe
export MSYS_NO_PATHCONV=1

image="$1"
container="npipe-test-$$"
dir="$(mktemp -d)"
pid=""

cleanup() {
  status=$?
  if [ -n "$pid" ]; then kill "$pid" 2>/dev/null || true; wait "$pid" 2>/dev/null || true; fi
  docker rm -f "$container" >/dev/null 2>&1 || true
  cd / && rm -rf "$dir"
  exit "$status"
}
trap cleanup EXIT

cd "$dir"
docker create --name "$container" "$image" >/dev/null
docker cp "$container:/npipe.exe" npipe.exe
test "$(head -c 2 npipe.exe)" = "MZ"

if [ "${OS:-}" = "Windows_NT" ]; then
  export PIPE_NAME="$container"
  ./npipe.exe "\\\\.\\pipe\\${PIPE_NAME}" &
  pid=$!
  # shellcheck disable=SC2016 # the variables belong to PowerShell
  response="$(powershell -NoProfile -Command '
    $ErrorActionPreference = "Stop"
    $pipe = New-Object System.IO.Pipes.NamedPipeClientStream(".", $env:PIPE_NAME, "InOut")
    $pipe.Connect(15000)
    $request = "POST / HTTP/1.1`r`nHost: localhost`r`nConnection: close`r`nContent-Length: 5`r`n`r`nhello"
    $bytes = [System.Text.Encoding]::ASCII.GetBytes($request)
    $pipe.Write($bytes, 0, $bytes.Length)
    (New-Object System.IO.StreamReader($pipe)).ReadToEnd()
  ')"
  echo "$response"
  grep -qF "[echo] hello" <<<"$response"
fi
echo "npipe: ok"
