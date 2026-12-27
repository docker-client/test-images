# test-images

Container images for the integration tests of the [Docker Client](https://github.com/gesellix/docker-client)
and its [libraries](https://github.com/docker-client).

| Tool                         | Image                               | Platforms                                                              |
|------------------------------|-------------------------------------|------------------------------------------------------------------------|
| [echo-server](./echo-server) | `ghcr.io/docker-client/echo-server` | `linux/amd64`, `linux/arm64`, `windows/amd64` (`ltsc2022`, `ltsc2025`) |
| [npipe](./npipe)             | `ghcr.io/docker-client/npipe`       | `linux/amd64`, `linux/arm64`, `windows/amd64` (`ltsc2022`, `ltsc2025`) |
| [registry](./registry)       | `ghcr.io/docker-client/registry`    | `linux/amd64`, `linux/arm64`, `windows/amd64` (`ltsc2022`, `ltsc2025`) |
| [socat](./socat)             | `ghcr.io/docker-client/socat`       | `linux/amd64`, `linux/arm64`                                           |

- **echo-server**: an HTTP echo server with support for connection upgrades and scripted responses.
- **npipe**: an HTTP echo server on a Windows named pipe. The image only distributes `npipe.exe`, also for Linux hosts.
- **registry**: a throwaway [distribution](https://github.com/distribution/distribution) registry, built from the
  unmodified upstream Go module. The upstream version is set in [registry/go.mod](./registry/go.mod). It keeps debug
  logging and image deletion enabled, and has no authentication: only use it for tests.
- **socat**: exposes the Docker engine's unix socket on TCP port 2375. Anyone who can reach the port controls the
  Docker engine: only use it for tests.

## Layout

Each tool has its own directory, which is also the build context:

- `<tool>/linux/Dockerfile` and, optionally, `<tool>/windows/Dockerfile`
- `<tool>/test.sh <image>`: a smoke test, also run by the CI

The workflow `.github/workflows/<tool>.yml` calls the shared `image.yml`. A new tool also needs its directories
in `.github/dependabot.yml`.

```bash
docker build -f registry/linux/Dockerfile -t registry:test registry
./registry/test.sh registry:test
```

## Release

Each tool has its own version. Pushing a tag `<tool>/v<version>` (or creating a GitHub release with such a tag)
publishes `ghcr.io/docker-client/<tool>:<version>`, for example `registry/v3.1.5`.

The registry uses the upstream version. For another build of the same upstream version, append a number: `registry/v3.1.5-1`.
