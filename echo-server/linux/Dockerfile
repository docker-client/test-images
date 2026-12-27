FROM --platform=$BUILDPLATFORM golang:1.27.5-alpine AS build-backend
LABEL builder=true

ARG TARGETOS
ARG TARGETARCH
ENV CGO_ENABLED=0
ENV GOOS=$TARGETOS
ENV GOARCH=$TARGETARCH
ENV GO111MODULE=on

COPY go.mod go.sum *.go /app/
RUN cd /app && go mod download \
 && go build \
    -a \
    -ldflags '-s -w -extldflags "-static"' \
    -o /bin/main main.go hijack.go \
 && go build \
    -a \
    -ldflags "-s -w -extldflags \"-static\"" \
    -o /bin/cat cat.go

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

COPY --from=build-backend /bin/main /main
COPY --from=build-backend /bin/cat /cat
