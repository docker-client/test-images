FROM --platform=$BUILDPLATFORM golang:1.27.5-alpine AS build

ARG TARGETOS
ARG TARGETARCH
ENV CGO_ENABLED=0

WORKDIR /src
COPY go.mod go.sum ./
RUN go mod download
RUN GOOS=$TARGETOS GOARCH=$TARGETARCH go build -trimpath -tags grpcnotrace -ldflags "-s -w" \
    -o /out/registry github.com/distribution/distribution/v3/cmd/registry

FROM alpine:3.25.1

RUN apk add --no-cache ca-certificates

ENV OTEL_TRACES_EXPORTER=none
VOLUME ["/var/lib/registry"]
EXPOSE 5000
ENTRYPOINT ["registry"]
CMD ["serve", "/etc/distribution/config.yml"]

COPY config.yml /etc/distribution/config.yml
COPY --from=build /out/registry /bin/registry
