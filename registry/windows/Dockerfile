# The Windows version of the base image must match the host's version.
# golang:*-nanoserver selects the matching variant on its own, the final image needs WINDOWS_VERSION.
ARG WINDOWS_VERSION=ltsc2022

FROM golang:1.27.5-nanoserver AS build

ENV CGO_ENABLED=0

WORKDIR /src
COPY go.mod go.sum ./
RUN go mod download
RUN go build -trimpath -tags grpcnotrace -ldflags "-s -w" -o /out/registry.exe github.com/distribution/distribution/v3/cmd/registry

FROM mcr.microsoft.com/windows/nanoserver:${WINDOWS_VERSION}

ENV OTEL_TRACES_EXPORTER=none
EXPOSE 5000
ENTRYPOINT ["\\registry.exe"]
CMD ["serve", "C:\\etc\\distribution\\config.yml"]

COPY config.yml /etc/distribution/config.yml
COPY --from=build /out/registry.exe /registry.exe
