# test-image

A single image for the integration tests of the Docker Client, with the same tools on every platform:

| Path                         | Purpose                                                                       |
|------------------------------|-------------------------------------------------------------------------------|
| `/main` (default)            | HTTP echo server, with connection upgrades and deterministic scripted responses |
| [`/cat`](#cat)               | copies files or stdin to stdout                                               |
| [`/proxy`](#proxy)           | exposes the Docker engine on a TCP port                                       |
| [`/npipe.exe`](#npipeexe)    | HTTP echo server on a named pipe, for Windows hosts                           |
| `/gattaca.txt`               | a small text file                                                             |

Images are available at `ghcr.io/docker-client/test-image:<version>`
with `<version>` matching the Git tags `test-image/v<version>`.

Supported platforms:
- `linux/amd64`
- `linux/arm64/v8`
- `windows/amd64` (`ltsc2022`, `ltsc2025`)

---

## 🚀 Features

- **HTTP/1.1 Upgrade Handling** to raw TCP
- **Scripted deterministic responses** via JSON body
- **Interactive commands** in default mode (e.g. `reset`, `set 10`)
- **Cross-platform & container-friendly**
- **Useful for client protocol testing** and upgrade simulations

---

## 🔌 HTTP/1.1 Upgrade Endpoint

```
POST /api/stream HTTP/1.1
Connection: Upgrade
Upgrade: testproto
```

The server upgrades the connection and speaks raw TCP after switching protocols.

---

## 🧪 Default Behavior

When no script is provided, the server enters a simple interactive loop:

- Sends a counter every second:
  ```
  [0] scripted: counter: 0
  [1] scripted: counter: 1
  ...
  ```

- Accepts basic commands from the client:
  - `reset` → resets counter
  - `set <n>` → sets counter to `<n>`
  - any other input → "unknown command"

You can connect using the built-in client or tools like `nc`:

```bash
go run ./cmd/hijack-client
# or
{ echo -en "GET /api/stream HTTP/1.1\r\nHost: localhost\r\nConnection: Upgrade\r\nUpgrade: testproto\r\n\r\n"; cat; } | nc localhost 8080
```

---

## 📜 Scripted Responses (JSON)

Send a JSON payload with a `POST` request to `/api/stream`, along with Upgrade headers.

### Example Request:

```http
POST /api/stream HTTP/1.1
Host: localhost:8080
Connection: Upgrade
Upgrade: testproto
Content-Type: application/json

{
  "actions": [
    { "type": "response", "text": "first" },
    { "type": "delay",    "ms": 1000 },
    { "type": "response", "text": "second" },
    { "type": "close" }
  ]
}
```

### Supported Actions:

| Type       | Description                             | Example           |
|------------|-----------------------------------------|-------------------|
| `response` | Sends a line of text                    | `"text": "Hello"` |
| `delay`    | Waits before next action (milliseconds) | `"ms": 500`       |
| `close`    | Closes the TCP connection               | *(no parameters)* |

---

## 📁 Example Client

A simple Go client for interactive testing is available at:

```
./cmd/hijack-client
```

It connects to the server, performs the upgrade handshake, and allows typing commands live.

---

## 🐳 Docker

To run via Docker:

```bash
docker run --rm -it -p 8080:8080 ghcr.io/docker-client/test-image:<version>
```

---

## /cat

Works the same on Linux and Windows:

```bash
docker run --rm --entrypoint /cat ghcr.io/docker-client/test-image:<version> /gattaca.txt
docker run --rm -it --entrypoint /cat ghcr.io/docker-client/test-image:<version>
```

In a terminal, `Ctrl+D` at the start of a line ends the input. In Windows containers, press `Enter` after `Ctrl+D`,
because the console only delivers complete lines. `Ctrl+Z` and `Enter` works there, too.
Piped input is copied unchanged, including the bytes of these control characters.

---

## /proxy

Forwards TCP port 2375 to the unix socket or named pipe of the Docker engine.
Anyone who can reach the port controls the Docker engine: only use it for tests.

The default user of the image has no access to the engine, so another one is necessary:

```bash
# Linux
docker run --rm -p 127.0.0.1:2375:2375 --user root \
  -v /var/run/docker.sock:/var/run/docker.sock \
  --entrypoint /proxy ghcr.io/docker-client/test-image:<version>
```

```powershell
# Windows
docker run --rm -p 2375:2375 --user ContainerAdministrator `
  -v \\.\pipe\docker_engine:\\.\pipe\docker_engine `
  --entrypoint /proxy ghcr.io/docker-client/test-image:<version>
```

Use `-listen` and `-target` for another address, or another socket or pipe.

---

## /npipe.exe

Creates a named pipe on a Windows host and answers HTTP requests with their body, prefixed with `[echo]`.
Requests to `/exit` stop the server. The JVM has no built-in way to create a named pipe, so tests extract
the executable from the image. This works with the Linux variant of the image, too:

```powershell
docker create --name npipe ghcr.io/docker-client/test-image:<version>
docker cp npipe:/npipe.exe .
docker rm npipe
.\npipe.exe \\.\pipe\the_pipe
```

List the pipes with `Get-ChildItem \\.\pipe\`.

---

## 📫 Feedback

Issues and contributions welcome via GitHub.
