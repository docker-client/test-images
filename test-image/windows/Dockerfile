# The Windows version of the base image must match the host's version.
# golang:*-nanoserver selects the matching variant on its own, the final image needs WINDOWS_VERSION.
ARG WINDOWS_VERSION=ltsc2022

FROM golang:1.27.5-nanoserver AS build
LABEL builder=true

ENV CGO_ENABLED=0

WORKDIR /src
COPY go.mod go.sum ./
RUN go mod download
COPY cmd ./cmd
RUN go build -trimpath -ldflags "-s -w" -o /out/main ./cmd/echo-server \
 && go build -trimpath -ldflags "-s -w" -o /out/cat ./cmd/cat \
 && go build -trimpath -ldflags "-s -w" -o /out/proxy ./cmd/proxy \
 && go build -trimpath -ldflags "-s -w" -o /out/npipe.exe ./cmd/npipe

FROM mcr.microsoft.com/windows/nanoserver:${WINDOWS_VERSION}

ENV LANG=C.UTF-8
ENV SERVER_PORT=8080
#ENV GIN_MODE=release

COPY gattaca.txt /gattaca.txt

EXPOSE $SERVER_PORT
ENTRYPOINT [ "/main", "-listen-addr=0.0.0.0:${SERVER_PORT}" ]
CMD [ ]

COPY --from=build /out/main /main
COPY --from=build /out/cat /cat
COPY --from=build /out/proxy /proxy
COPY --from=build /out/npipe.exe /npipe.exe
