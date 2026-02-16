# Quick Start Guide

Get up and running with your self-signed CA in 5 minutes!

## Prerequisites

- Debian/Ubuntu-based system
- OpenSSL installed (`sudo apt install openssl`)
- Basic terminal knowledge

## Step 1: Clone the Repository

```bash
git clone https://github.com/RubikMH/self-signed-ca.git
cd self-signed-ca
```

## Step 2: Create Your CA

```bash
chmod +x scripts/*.sh
./scripts/setup-ca.sh
```

You'll be prompted to:
1. Create a strong passphrase for your CA (remember this!)
2. Fill in CA details (or press Enter for defaults)

Default values:
- Country: IR
- State: Tehran
- Organization: Rubik's Certificate Authority
- Common Name: Rubik Root CA

## Step 3: Generate Your First Certificate

```bash
./scripts/sign-certificate.sh example.com
```

For wildcard or multiple domains:
```bash
./scripts/sign-certificate.sh example.com "DNS:*.example.com,DNS:api.example.com"
```

## Step 4: Use Your Certificates

### For Kubernetes

```bash
# Create TLS secret
kubectl create secret tls example-tls \
  --cert=~/my-ca/certs/example.com-cert.pem \
  --key=~/my-ca/private/example.com-key.pem \
  -n your-namespace
```

### For Docker/Harbor

```bash
# Trust CA in Docker
sudo mkdir -p /etc/docker/certs.d/harbor.example.com
sudo cp ~/my-ca/certs/ca-cert.pem /etc/docker/certs.d/harbor.example.com/ca.crt
sudo systemctl restart docker

# Login
docker login harbor.example.com
```

### For System-Wide Trust (Linux)

```bash
# Add to system CA store
sudo cp ~/my-ca/certs/ca-cert.pem /usr/local/share/ca-certificates/my-ca.crt
sudo update-ca-certificates
```

## Common Use Cases

### GitLab (Simorgh)

```bash
# Generate certificate
./scripts/sign-certificate.sh gitlab.rubikmh.io \
  "DNS:gitlab.rubikmh.io,DNS:registry.gitlab.rubikmh.io"

# Create K8s secret
kubectl create secret tls gitlab-tls \
  --cert=~/my-ca/certs/gitlab.rubikmh.io-cert.pem \
  --key=~/my-ca/private/gitlab.rubikmh.io-key.pem \
  -n gitlab
```

### Harbor Registry (Darya)

```bash
# Generate certificate
./scripts/sign-certificate.sh harbor.rubikmh.io

# Setup for Harbor
sudo mkdir -p /data/harbor/ssl
sudo cp ~/my-ca/certs/harbor.rubikmh.io-cert.pem /data/harbor/ssl/
sudo cp ~/my-ca/private/harbor.rubikmh.io-key.pem /data/harbor/ssl/
sudo cp ~/my-ca/certs/ca-cert.pem /data/harbor/ssl/
```

### ArgoCD (Rostam)

```bash
# Generate certificate
./scripts/sign-certificate.sh argocd.rubikmh.io

# Create K8s secret
kubectl create secret tls argocd-server-tls \
  --cert=~/my-ca/certs/argocd.rubikmh.io-cert.pem \
  --key=~/my-ca/private/argocd.rubikmh.io-key.pem \
  -n argocd
```

## Useful Commands

### View Certificate Details

```bash
./scripts/view-certificate.sh ~/my-ca/certs/example.com-cert.pem
```

### Verify Certificate

```bash
openssl verify -CAfile ~/my-ca/certs/ca-cert.pem ~/my-ca/certs/example.com-cert.pem
```

### List All Certificates

```bash
ls -la ~/my-ca/certs/
```

### Check Certificate Expiration

```bash
openssl x509 -in ~/my-ca/certs/example.com-cert.pem -noout -dates
```

## Directory Structure

After setup, you'll have:

```
~/my-ca/
├── private/              # Private keys (chmod 700)
│   ├── ca-key.pem       # CA private key (KEEP SECURE!)
│   └── example.com-key.pem
├── certs/               # Certificates
│   ├── ca-cert.pem      # CA certificate (distribute this)
│   └── example.com-cert.pem
├── csr/                 # Certificate signing requests
├── newcerts/            # Backup of signed certificates
├── index.txt            # Certificate database
├── serial               # Serial number tracker
└── openssl-ca.cnf       # OpenSSL configuration
```

## Troubleshooting

### Certificate not trusted in browser

Trust the CA certificate:
```bash
sudo cp ~/my-ca/certs/ca-cert.pem /usr/local/share/ca-certificates/my-ca.crt
sudo update-ca-certificates
```

Then restart your browser.

### Docker doesn't trust certificate

```bash
sudo mkdir -p /etc/docker/certs.d/your-registry.com
sudo cp ~/my-ca/certs/ca-cert.pem /etc/docker/certs.d/your-registry.com/ca.crt
sudo systemctl restart docker
```

### Kubernetes pod doesn't trust certificate

Create a ConfigMap with the CA:
```bash
kubectl create configmap ca-cert \
  --from-file=ca.crt=~/my-ca/certs/ca-cert.pem \
  -n your-namespace
```

Mount it in your pod (see examples/).

## Next Steps

- Read the full [README.md](README.md)
- Check [examples/kubernetes/](examples/kubernetes/) for K8s integration
- Check [examples/docker/](examples/docker/) for Docker integration
- Review [docs/troubleshooting.md](docs/troubleshooting.md) for common issues
- Read [docs/certificate-management.md](docs/certificate-management.md) for best practices

## Security Reminders

✅ **Keep your CA private key secure!** (`~/my-ca/private/ca-key.pem`)
✅ **Backup your CA regularly** (encrypted backups)
✅ **Use strong passphrases**
✅ **Monitor certificate expiration**
✅ **Never commit private keys to git**

## Getting Help

- Check [troubleshooting guide](docs/troubleshooting.md)
- Open an issue on [GitHub](https://github.com/RubikMH/self-signed-ca/issues)
- Review existing issues and discussions

Happy certificate managing! 🔐
