#!/usr/bin/env bash
# Smoke test: HTTP echo, a scripted connection upgrade, and /cat.
# Usage: echo-server/test.sh <image>
set -euo pipefail
# Git Bash on Windows must not translate paths like /cat
export MSYS_NO_PATHCONV=1

image="$1"
container="echo-server-test-$$"
tty_container="${container}-tty"

cleanup() {
  status=$?
  if [ "$status" -ne 0 ]; then docker logs --tail 50 "$container" || true; fi
  docker rm -f "$container" "$tty_container" >/dev/null 2>&1 || true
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
# piped data must not be cut off at Ctrl+D (0x04)
test "$(printf 'a\004b' | docker run --rm -i --entrypoint /cat "$image" | od -An -tx1 | tr -d ' \r\n')" = "610462"

# Ctrl+D must end the input of a terminal. The Docker CLI needs a real terminal for `-it`, so we use the attach API.
# On Linux that's a feature of the kernel, on Windows it's implemented in /cat.
if [ "${OS:-}" = "Windows_NT" ]; then
  export TTY_CONTAINER="$tty_container"
  docker run -d -i -t --name "$tty_container" --entrypoint /cat "$image" >/dev/null
  # shellcheck disable=SC2016 # the variables belong to PowerShell
  powershell -NoProfile -Command '
    $ErrorActionPreference = "Stop"
    $pipe = New-Object System.IO.Pipes.NamedPipeClientStream(".", "docker_engine", "InOut")
    $pipe.Connect(15000)
    function Send($text) {
      $bytes = [System.Text.Encoding]::ASCII.GetBytes($text)
      $pipe.Write($bytes, 0, $bytes.Length)
      $pipe.Flush()
      Start-Sleep -Seconds 2
    }
    Send "POST /containers/$($env:TTY_CONTAINER)/attach?stream=1&stdin=1&stdout=1 HTTP/1.1`r`nHost: docker`r`nConnection: Upgrade`r`nUpgrade: tcp`r`nContent-Length: 0`r`n`r`n"
    Send "hello tty`r"
    if ((docker inspect -f "{{.State.Running}}" $env:TTY_CONTAINER) -ne "true") { throw "/cat exited before Ctrl+D" }
    Send "$([char]4)`r"
    for ($i = 0; $i -lt 15; $i++) {
      if ((docker inspect -f "{{.State.Running}}" $env:TTY_CONTAINER) -eq "false") { exit 0 }
      Start-Sleep -Seconds 1
    }
    throw "/cat is still running after Ctrl+D"
  '
  test "$(docker inspect -f '{{.State.ExitCode}}' "$tty_container")" = "0"
  docker logs "$tty_container" | grep -F "hello tty"
fi
echo "echo-server: ok"
