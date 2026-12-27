#!/usr/bin/env bash
# Smoke test: the echo server, /cat, /proxy, and /npipe.exe.
# Usage: test-image/test.sh <image>
set -euo pipefail
# Git Bash on Windows must not translate paths like /cat
export MSYS_NO_PATHCONV=1

image="$1"
container="test-image-$$"
tty_container="${container}-tty"
proxy_container="${container}-proxy"
npipe_container="${container}-npipe"
dir="$(mktemp -d)"
# docker.exe doesn't know the /tmp of Git Bash
if [ "${OS:-}" = "Windows_NT" ]; then dir="$(cygpath -m "$dir")"; fi
npipe_pid=""

cleanup() {
  status=$?
  if [ "$status" -ne 0 ]; then
    for c in "$container" "$tty_container" "$proxy_container"; do
      echo "--- logs of $c"
      docker logs --tail 50 "$c" 2>&1 || true
    done
  fi
  if [ -n "$npipe_pid" ]; then kill "$npipe_pid" 2>/dev/null || true; wait "$npipe_pid" 2>/dev/null || true; fi
  docker rm -f "$container" "$tty_container" "$proxy_container" "$npipe_container" >/dev/null 2>&1 || true
  rm -rf "$dir"
  exit "$status"
}
trap cleanup EXIT

echo "=== echo server"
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

echo "=== /cat"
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
echo "=== /proxy"
if [ "${OS:-}" = "Windows_NT" ]; then
  proxy_options=(--user ContainerAdministrator -v '\\.\pipe\docker_engine:\\.\pipe\docker_engine' -p 2375)
else
  proxy_options=(--user root -v /var/run/docker.sock:/var/run/docker.sock -p 127.0.0.1::2375)
fi
docker run -d --name "$proxy_container" "${proxy_options[@]}" --entrypoint /proxy "$image" >/dev/null
proxy_port="$(docker port "$proxy_container" 2375/tcp | head -n 1 | sed 's/.*://')"
test "$(curl -fsS --retry 10 --retry-delay 1 --retry-all-errors "http://localhost:${proxy_port}/_ping")" = "OK"
# the end of stdin must reach the container, while its output is still on the way back
test "$(printf 'via proxy' | DOCKER_HOST="tcp://localhost:${proxy_port}" docker run --rm -i --entrypoint /cat "$image")" = "via proxy"

echo "=== /npipe.exe"
docker create --name "$npipe_container" "$image" >/dev/null
docker cp "$npipe_container:/npipe.exe" "$dir/npipe.exe"
test "$(head -c 2 "$dir/npipe.exe")" = "MZ"

if [ "${OS:-}" = "Windows_NT" ]; then
  export PIPE_NAME="$npipe_container"
  "$dir/npipe.exe" "\\\\.\\pipe\\${PIPE_NAME}" &
  npipe_pid=$!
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
echo "test-image: ok"
