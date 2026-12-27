# test-images

Container images for the integration tests of the [Docker Client](https://github.com/gesellix/docker-client)
and its [libraries](https://github.com/docker-client).

| Tool                       | Image                              | Platforms                                                              |
|----------------------------|------------------------------------|------------------------------------------------------------------------|
| [registry](./registry)     | `ghcr.io/docker-client/registry`   | `linux/amd64`, `linux/arm64`, `windows/amd64` (`ltsc2022`, `ltsc2025`) |
| [test-image](./test-image) | `ghcr.io/docker-client/test-image` | `linux/amd64`, `linux/arm64`, `windows/amd64` (`ltsc2022`, `ltsc2025`) |

- **registry**: a throwaway [distribution](https://github.com/distribution/distribution) registry, built from the
  unmodified upstream Go module. The upstream version is set in [registry/go.mod](./registry/go.mod). It keeps debug
  logging and image deletion enabled, and has no authentication: only use it for tests.
- **test-image**: an echo server, and small tools for tests: `/cat`, a `/proxy` to the Docker engine, and `/npipe.exe`.

`test-image` replaces the separate images `echo-server`, `npipe`, and `socat`. Their last versions stay available:
`ghcr.io/docker-client/echo-server:2.1.1`, `ghcr.io/docker-client/npipe:2.1.1`, and `ghcr.io/docker-client/socat:1.0.0`.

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
