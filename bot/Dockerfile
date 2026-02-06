# Build stage
FROM golang:1.21-alpine AS builder

# Install build tools (git for fetching, gcc/musl-dev for CGO dependencies)
RUN apk add --no-cache git gcc musl-dev

WORKDIR /app

# Copy dependency definition
COPY go.mod ./

# Copy source code
COPY . .

# Tidy dependencies and build
RUN go mod tidy
RUN go build -o zap-bot main.go

# Final stage
FROM alpine:latest

WORKDIR /root/

COPY --from=builder /app/zap-bot .

# Install basic tools for debugging
RUN apk add --no-cache curl jq

ENTRYPOINT ["./zap-bot"]