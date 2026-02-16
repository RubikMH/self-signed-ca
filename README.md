# Self-Signed Certificate Authority (CA) Toolkit

A comprehensive toolkit for creating and managing your own Certificate Authority on Debian/Ubuntu systems. Perfect for Kubernetes clusters, self-hosted services, and internal infrastructure.

## 🎯 Features

- **Easy Setup**: Automated scripts for CA creation
- **Well-Organized**: Clean directory structure following CA best practices
- **Kubernetes Ready**: Examples for integrating with K8s clusters
- **Comprehensive Documentation**: Step-by-step guides and examples
- **Production-Ready**: Secure defaults and proper permissions

## 📋 Prerequisites

- Debian/Ubuntu-based system
- OpenSSL installed
- Basic knowledge of PKI concepts

## 🚀 Quick Start

### 1. Clone the Repository

```bash
git clone https://github.com/RubikMH/self-signed-ca.git
cd self-signed-ca
```

### 2. Run the Setup Script

```bash
chmod +x scripts/setup-ca.sh
./scripts/setup-ca.sh
```

The script will guide you through:
- Creating the CA directory structure
- Generating the CA private key (with passphrase protection)
- Creating the CA certificate
- Setting up the database files

### 3. (Optional) Generate Server Certificates

```bash
chmod +x scripts/sign-certificate.sh
./scripts/sign-certificate.sh example.com
```

## 📁 Directory Structure

After setup, your CA will have the following structure:

```
my-ca/
├── private/           # Private keys (chmod 700)
│   └── ca-key.pem    # CA private key
├── certs/            # Signed certificates
│   └── ca-cert.pem   # CA certificate
├── csr/              # Certificate signing requests
├── newcerts/         # Newly signed certificates (backup)
├── index.txt         # Certificate database
├── serial            # Serial number tracker
└── openssl-ca.cnf    # OpenSSL configuration
```

## 🔧 Usage

### Creating a Server Certificate

1. **Generate a certificate for your domain:**

```bash
./scripts/sign-certificate.sh yourdomain.com
```

2. **Generate with Subject Alternative Names (SANs):**

```bash
./scripts/sign-certificate.sh yourdomain.com "DNS:*.yourdomain.com,DNS:api.yourdomain.com,IP:192.168.1.100"
```

3. **The script will create:**
   - `my-ca/private/yourdomain.com-key.pem` - Private key
   - `my-ca/certs/yourdomain.com-cert.pem` - Signed certificate

### Viewing Certificate Information

```bash
# View CA certificate details
openssl x509 -noout -text -in my-ca/certs/ca-cert.pem

# View a server certificate
openssl x509 -noout -text -in my-ca/certs/yourdomain.com-cert.pem

# Verify certificate chain
openssl verify -CAfile my-ca/certs/ca-cert.pem my-ca/certs/yourdomain.com-cert.pem
```

### Revoking a Certificate

```bash
./scripts/revoke-certificate.sh my-ca/certs/yourdomain.com-cert.pem
```

## 🐳 Kubernetes Integration

### Create a Secret from CA Certificate

```bash
kubectl create secret generic ca-certificate \
  --from-file=ca.crt=my-ca/certs/ca-cert.pem \
  -n your-namespace
```

### Create TLS Secret for Applications

```bash
kubectl create secret tls yourdomain-tls \
  --cert=my-ca/certs/yourdomain.com-cert.pem \
  --key=my-ca/private/yourdomain.com-key.pem \
  -n your-namespace
```

### Trust CA in All Pods

Create a ConfigMap with the CA certificate:

```yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: ca-certificates
  namespace: kube-system
data:
  ca.crt: |
    -----BEGIN CERTIFICATE-----
    <your CA certificate content>
    -----END CERTIFICATE-----
```

See [examples/kubernetes](examples/kubernetes) for complete manifests.

## 🔐 Security Best Practices

1. **Protect Your CA Private Key**
   - Always use a strong passphrase
   - Store the key securely (consider encrypted storage)
   - Never commit private keys to version control
   - Backup encrypted to secure location

2. **Certificate Validity**
   - Default: 375 days for server certificates
   - CA certificate: 10 years (3650 days)
   - Adjust in configuration as needed

3. **Key Sizes**
   - CA key: 4096 bits
   - Server keys: 2048 bits minimum (4096 recommended)

4. **Access Control**
   - Private directory: `chmod 700`
   - Private keys: `chmod 400`
   - Certificates: `chmod 644`

## 📚 Common Use Cases

### GitLab (Simorgh) with Self-Signed Certificate

```bash
# Generate certificate for GitLab
./scripts/sign-certificate.sh gitlab.rubikmh.io "DNS:gitlab.rubikmh.io,DNS:registry.gitlab.rubikmh.io"

# Create Kubernetes secret
kubectl create secret tls gitlab-tls \
  --cert=my-ca/certs/gitlab.rubikmh.io-cert.pem \
  --key=my-ca/private/gitlab.rubikmh.io-key.pem \
  -n gitlab
```

### Harbor Registry (Darya)

```bash
# Generate certificate for Harbor
./scripts/sign-certificate.sh harbor.rubikmh.io

# Copy to Harbor directory
sudo mkdir -p /data/harbor/ssl
sudo cp my-ca/certs/harbor.rubikmh.io-cert.pem /data/harbor/ssl/
sudo cp my-ca/private/harbor.rubikmh.io-key.pem /data/harbor/ssl/
```

### ArgoCD (Rostam)

```bash
# Generate certificate
./scripts/sign-certificate.sh argocd.rubikmh.io

# Create secret
kubectl create secret tls argocd-server-tls \
  --cert=my-ca/certs/argocd.rubikmh.io-cert.pem \
  --key=my-ca/private/argocd.rubikmh.io-key.pem \
  -n argocd
```

### Trust CA System-Wide (Debian/Ubuntu)

```bash
# Copy CA certificate
sudo cp my-ca/certs/ca-cert.pem /usr/local/share/ca-certificates/my-ca.crt

# Update CA store
sudo update-ca-certificates
```

### Trust CA in Docker

```bash
# Copy to Docker cert directory
sudo mkdir -p /etc/docker/certs.d/harbor.rubikmh.io
sudo cp my-ca/certs/ca-cert.pem /etc/docker/certs.d/harbor.rubikmh.io/ca.crt

# Restart Docker
sudo systemctl restart docker
```

## 🛠️ Configuration

### Customize OpenSSL Configuration

Edit `openssl-ca.cnf` to adjust:
- Certificate validity periods
- Key usage extensions
- Policy requirements
- Default values

### Environment Variables

The scripts support these environment variables:

```bash
export CA_DIR="$HOME/my-ca"                    # CA directory location
export CA_KEY_SIZE="4096"                       # CA key size
export SERVER_KEY_SIZE="2048"                   # Server key size
export CERT_DAYS="375"                          # Certificate validity
export CA_COUNTRY="IR"                          # Default country
export CA_ORG="Rubik's Certificate Authority"   # Organization name
```

## 📖 Additional Documentation

- [Certificate Management Guide](docs/certificate-management.md)
- [Troubleshooting Common Issues](docs/troubleshooting.md)
- [Kubernetes Examples](examples/kubernetes/)
- [Docker Integration](examples/docker/)

## 🔄 Backup and Restore

### Backup Your CA

```bash
# Backup entire CA directory (encrypted)
tar czf - my-ca | gpg --symmetric --cipher-algo AES256 -o ca-backup-$(date +%Y%m%d).tar.gz.gpg
```

### Restore from Backup

```bash
# Decrypt and extract
gpg --decrypt ca-backup-20250216.tar.gz.gpg | tar xz
```

## ⚠️ Important Notes

- This CA is for **internal/development use only**
- Not trusted by browsers by default (requires manual installation)
- For production internet-facing services, use certificates from trusted CAs (Let's Encrypt, DigiCert, etc.)
- Keep your CA private key secure and backed up

## 🤝 Contributing

Contributions are welcome! Please feel free to submit a Pull Request.

## 📝 License

MIT License - See [LICENSE](LICENSE) file for details

## 👤 Author

**Rubik**
- GitHub: [@RubikMH](https://github.com/RubikMH)
- Infrastructure: rubikmh.io

## 🙏 Acknowledgments

- OpenSSL community
- Kubernetes documentation
- DevOps best practices

---

**Made with ❤️ for self-hosted infrastructure**
