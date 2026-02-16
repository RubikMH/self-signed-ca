# Docker Integration Examples

This guide shows how to use your self-signed CA with Docker and Docker registries.

## Table of Contents

1. [Trust CA in Docker](#trust-ca-in-docker)
2. [Harbor Registry Setup](#harbor-registry-setup)
3. [Docker Compose with Custom Certificates](#docker-compose-with-custom-certificates)
4. [Dockerfile with CA Certificate](#dockerfile-with-ca-certificate)

## Trust CA in Docker

### Linux (Debian/Ubuntu)

```bash
# Copy CA certificate to Docker cert directory
sudo mkdir -p /etc/docker/certs.d/your-registry.com
sudo cp my-ca/certs/ca-cert.pem /etc/docker/certs.d/your-registry.com/ca.crt

# For Harbor with notary
sudo mkdir -p /etc/docker/certs.d/harbor.rubikmh.io
sudo cp my-ca/certs/ca-cert.pem /etc/docker/certs.d/harbor.rubikmh.io/ca.crt

# Restart Docker daemon
sudo systemctl restart docker

# Test login
docker login harbor.rubikmh.io
```

### System-Wide Trust (Debian/Ubuntu)

```bash
# Copy to system CA store
sudo cp my-ca/certs/ca-cert.pem /usr/local/share/ca-certificates/my-ca.crt

# Update CA certificates
sudo update-ca-certificates

# Restart Docker
sudo systemctl restart docker
```

### macOS

```bash
# Add to system keychain
sudo security add-trusted-cert -d -r trustRoot \
  -k /Library/Keychains/System.keychain \
  my-ca/certs/ca-cert.pem

# Restart Docker Desktop
# Docker → Preferences → Resources → Restart
```

### Windows

```powershell
# Import certificate to Windows certificate store
Import-Certificate -FilePath "my-ca\certs\ca-cert.pem" -CertStoreLocation Cert:\LocalMachine\Root

# Restart Docker Desktop
Restart-Service docker
```

## Harbor Registry Setup

### Generate Harbor Certificates

```bash
./scripts/sign-certificate.sh harbor.rubikmh.io \
  "DNS:harbor.rubikmh.io,DNS:notary.harbor.rubikmh.io"
```

### Configure Harbor with Self-Signed Certificates

#### docker-compose.yml

```yaml
version: '3.8'

services:
  proxy:
    image: goharbor/nginx-photon:v2.9.0
    container_name: nginx
    restart: always
    volumes:
      - ./common/config/nginx:/etc/nginx:z
      - /data/harbor/ssl/harbor.rubikmh.io-cert.pem:/etc/nginx/cert/server.crt:z
      - /data/harbor/ssl/harbor.rubikmh.io-key.pem:/etc/nginx/cert/server.key:z
    ports:
      - 443:8443
      - 80:8080
    networks:
      - harbor
    depends_on:
      - core
      - portal
      - registry

  core:
    image: goharbor/harbor-core:v2.9.0
    container_name: harbor-core
    restart: always
    env_file:
      - ./common/config/core/env
    volumes:
      - /data/harbor/ca-download/:/etc/core/ca/:z
      - /data/harbor/ssl/ca-cert.pem:/etc/core/ca/ca.crt:z
    networks:
      - harbor
    depends_on:
      - registry
      - redis
      - postgresql

networks:
  harbor:
    external: false
```

#### harbor.yml Configuration

```yaml
hostname: harbor.rubikmh.io

http:
  port: 80

https:
  port: 443
  certificate: /data/harbor/ssl/harbor.rubikmh.io-cert.pem
  private_key: /data/harbor/ssl/harbor.rubikmh.io-key.pem

external_url: https://harbor.rubikmh.io

harbor_admin_password: your_password_here

database:
  password: your_db_password
  max_idle_conns: 100
  max_open_conns: 900

data_volume: /data/harbor

storage_service:
  ca_bundle: /data/harbor/ssl/ca-cert.pem
```

### Setup Script for Harbor

```bash
#!/bin/bash

# Harbor setup with self-signed certificates
HARBOR_DIR="/data/harbor"
CA_DIR="$HOME/my-ca"
DOMAIN="harbor.rubikmh.io"

# Create directories
sudo mkdir -p $HARBOR_DIR/{ssl,ca-download,data}

# Copy certificates
sudo cp $CA_DIR/certs/${DOMAIN}-cert.pem $HARBOR_DIR/ssl/
sudo cp $CA_DIR/private/${DOMAIN}-key.pem $HARBOR_DIR/ssl/
sudo cp $CA_DIR/certs/ca-cert.pem $HARBOR_DIR/ssl/
sudo cp $CA_DIR/certs/ca-cert.pem $HARBOR_DIR/ca-download/

# Set permissions
sudo chmod 644 $HARBOR_DIR/ssl/${DOMAIN}-cert.pem
sudo chmod 600 $HARBOR_DIR/ssl/${DOMAIN}-key.pem
sudo chmod 644 $HARBOR_DIR/ssl/ca-cert.pem

# Trust CA in Docker
sudo mkdir -p /etc/docker/certs.d/${DOMAIN}
sudo cp $CA_DIR/certs/ca-cert.pem /etc/docker/certs.d/${DOMAIN}/ca.crt
sudo systemctl restart docker

echo "Harbor certificates installed successfully!"
echo "Update harbor.yml and run: sudo ./install.sh"
```

## Docker Compose with Custom Certificates

### Example: GitLab with Self-Signed Cert

```yaml
version: '3.8'

services:
  gitlab:
    image: gitlab/gitlab-ce:latest
    container_name: gitlab
    restart: always
    hostname: gitlab.rubikmh.io
    environment:
      GITLAB_OMNIBUS_CONFIG: |
        external_url 'https://gitlab.rubikmh.io'
        nginx['ssl_certificate'] = "/etc/gitlab/ssl/gitlab.rubikmh.io-cert.pem"
        nginx['ssl_certificate_key'] = "/etc/gitlab/ssl/gitlab.rubikmh.io-key.pem"
        gitlab_rails['gitlab_shell_ssh_port'] = 2222
    ports:
      - '80:80'
      - '443:443'
      - '2222:22'
    volumes:
      - ./config:/etc/gitlab
      - ./logs:/var/log/gitlab
      - ./data:/var/opt/gitlab
      - ./ssl/gitlab.rubikmh.io-cert.pem:/etc/gitlab/ssl/gitlab.rubikmh.io-cert.pem:ro
      - ./ssl/gitlab.rubikmh.io-key.pem:/etc/gitlab/ssl/gitlab.rubikmh.io-key.pem:ro
      - ./ssl/ca-cert.pem:/etc/gitlab/ssl/ca-cert.pem:ro
    networks:
      - gitlab_network

networks:
  gitlab_network:
    driver: bridge
```

### Example: MinIO with Self-Signed Cert

```yaml
version: '3.8'

services:
  minio:
    image: minio/minio:latest
    container_name: minio
    restart: always
    command: server /data --console-address ":9001"
    environment:
      MINIO_ROOT_USER: admin
      MINIO_ROOT_PASSWORD: your_password
    ports:
      - "9000:9000"
      - "9001:9001"
    volumes:
      - ./data:/data
      - ./certs/public.crt:/root/.minio/certs/public.crt:ro
      - ./certs/private.key:/root/.minio/certs/private.key:ro
      - ./certs/ca.crt:/root/.minio/certs/CAs/ca.crt:ro
    networks:
      - minio_network

networks:
  minio_network:
    driver: bridge
```

## Dockerfile with CA Certificate

### Base Image with Custom CA

```dockerfile
FROM debian:12-slim

# Copy CA certificate
COPY ca-cert.pem /usr/local/share/ca-certificates/custom-ca.crt

# Update CA certificates
RUN apt-get update && \
    apt-get install -y ca-certificates && \
    update-ca-certificates && \
    apt-get clean && \
    rm -rf /var/lib/apt/lists/*

# Your application setup
COPY app /app
WORKDIR /app

CMD ["./your-app"]
```

### Alpine Linux

```dockerfile
FROM alpine:3.18

# Copy CA certificate
COPY ca-cert.pem /usr/local/share/ca-certificates/custom-ca.crt

# Update CA certificates
RUN apk add --no-cache ca-certificates && \
    update-ca-certificates

WORKDIR /app
COPY app .

CMD ["./your-app"]
```

### Node.js Application

```dockerfile
FROM node:18-alpine

# Copy CA certificate
COPY ca-cert.pem /usr/local/share/ca-certificates/custom-ca.crt

# Update system CA and Node.js
RUN apk add --no-cache ca-certificates && \
    update-ca-certificates

# Set Node.js to use system CA
ENV NODE_EXTRA_CA_CERTS=/etc/ssl/certs/ca-certificates.crt

WORKDIR /app
COPY package*.json ./
RUN npm ci --only=production

COPY . .

CMD ["node", "server.js"]
```

### Python Application

```dockerfile
FROM python:3.11-slim

# Copy CA certificate
COPY ca-cert.pem /usr/local/share/ca-certificates/custom-ca.crt

# Update CA certificates
RUN apt-get update && \
    apt-get install -y ca-certificates && \
    update-ca-certificates && \
    apt-get clean

# Set Python to use system CA
ENV REQUESTS_CA_BUNDLE=/etc/ssl/certs/ca-certificates.crt
ENV SSL_CERT_FILE=/etc/ssl/certs/ca-certificates.crt

WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

COPY . .

CMD ["python", "app.py"]
```

### Java Application

```dockerfile
FROM openjdk:17-slim

# Copy CA certificate
COPY ca-cert.pem /tmp/custom-ca.crt

# Import to Java keystore
RUN keytool -import -trustcacerts \
    -alias custom-ca \
    -file /tmp/custom-ca.crt \
    -keystore $JAVA_HOME/lib/security/cacerts \
    -storepass changeit \
    -noprompt && \
    rm /tmp/custom-ca.crt

WORKDIR /app
COPY target/app.jar .

CMD ["java", "-jar", "app.jar"]
```

## Docker Registry Mirror Configuration

### Configure Docker Daemon for Registry Mirror

```json
{
  "insecure-registries": [],
  "registry-mirrors": ["https://harbor.rubikmh.io"],
  "log-driver": "json-file",
  "log-opts": {
    "max-size": "10m",
    "max-file": "3"
  }
}
```

Save to `/etc/docker/daemon.json` and restart:

```bash
sudo systemctl restart docker
```

## Testing

### Test Registry Connection

```bash
# Test SSL connection
openssl s_client -connect harbor.rubikmh.io:443 -CAfile my-ca/certs/ca-cert.pem

# Docker login
docker login harbor.rubikmh.io

# Push test image
docker tag alpine:latest harbor.rubikmh.io/library/alpine:test
docker push harbor.rubikmh.io/library/alpine:test

# Pull test image
docker pull harbor.rubikmh.io/library/alpine:test
```

### Debug Certificate Issues

```bash
# View Docker logs
sudo journalctl -u docker -f

# Check certificate in container
docker run --rm -it alpine sh
apk add openssl
openssl x509 -in /etc/ssl/certs/custom-ca.crt -text -noout
```

## Multi-Stage Build with CA

```dockerfile
# Build stage
FROM golang:1.21-alpine AS builder

COPY ca-cert.pem /usr/local/share/ca-certificates/
RUN apk add --no-cache ca-certificates git && \
    update-ca-certificates

WORKDIR /build
COPY go.mod go.sum ./
RUN go mod download

COPY . .
RUN CGO_ENABLED=0 go build -o app .

# Runtime stage
FROM alpine:3.18

COPY ca-cert.pem /usr/local/share/ca-certificates/
RUN apk add --no-cache ca-certificates && \
    update-ca-certificates

COPY --from=builder /build/app /app

CMD ["/app"]
```

For more Docker examples and troubleshooting, refer to the main README.
