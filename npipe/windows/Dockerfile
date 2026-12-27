# The Windows version of the base image must match the host's version.
# golang:*-nanoserver selects the matching variant on its own, the final image needs WINDOWS_VERSION.
ARG WINDOWS_VERSION=ltsc2022

FROM golang:1.27.5-nanoserver AS build-backend

ENV CGO_ENABLED=0
ENV GO111MODULE=on
ENV GOARCH=amd64
ENV GOOS=windows

COPY go.mod go.sum main.go /app/
RUN cd /app && go mod download \
 && go build \
    -a \
    -ldflags "-s -w -extldflags \"-static\"" \
    -o /bin/npipe.exe main.go

FROM mcr.microsoft.com/windows/nanoserver:${WINDOWS_VERSION}

ENV LANG=C.UTF-8

# we don't really need to run this image, but we add a CMD
# to make it run more convenient
CMD /npipe.exe

COPY --from=build-backend /bin/npipe.exe /npipe.exe
