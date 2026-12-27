FROM --platform=$BUILDPLATFORM golang:1.27.5-alpine AS build
LABEL builder=true

ARG TARGETOS
ARG TARGETARCH
ENV CGO_ENABLED=0

WORKDIR /src
COPY go.mod go.sum ./
RUN go mod download
COPY cmd ./cmd
RUN export GOOS=$TARGETOS GOARCH=$TARGETARCH \
 && go build -trimpath -ldflags "-s -w" -o /out/main ./cmd/echo-server \
 && go build -trimpath -ldflags "-s -w" -o /out/cat ./cmd/cat \
 && go build -trimpath -ldflags "-s -w" -o /out/proxy ./cmd/proxy
# only runs on Windows hosts, but can be extracted from every variant of the image
RUN GOOS=windows GOARCH=amd64 go build -trimpath -ldflags "-s -w" -o /out/npipe.exe ./cmd/npipe

FROM alpine:3.25.1

ENV LANG=C.UTF-8
ENV SERVER_PORT=8080
#ENV GIN_MODE=release

COPY gattaca.txt /gattaca.txt

EXPOSE $SERVER_PORT
ENTRYPOINT [ "/main", "-listen-addr=0.0.0.0:${SERVER_PORT}" ]
CMD [ ]

RUN apk --no-cache add ca-certificates \
 && adduser -DH user
USER user

COPY --from=build /out/ /
