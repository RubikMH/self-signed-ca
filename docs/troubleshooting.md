# Troubleshooting Guide

Common issues and solutions when working with self-signed certificates.

## Table of Contents

1. [Certificate Generation Issues](#certificate-generation-issues)
2. [Trust Issues](#trust-issues)
3. [Kubernetes Issues](#kubernetes-issues)
4. [Docker Issues](#docker-issues)
5. [Browser Issues](#browser-issues)
6. [SSL/TLS Connection Errors](#ssltls-connection-errors)

## Certificate Generation Issues

### Error: "CA private key not found"

**Problem**: The CA setup wasn't completed or the private key is in the wrong location.

**Solution**:
```bash
# Check if CA exists
ls -la ~/my-ca/private/ca-key.pem
ls -la ~/my-ca/certs/ca-cert.pem

# If missing, run setup again
cd /path/to/self-signed-ca
./scripts/setup-ca.sh
```

### Error: "unable to load certificate"

**Problem**: Certificate file is corrupted or has wrong permissions.

**Solution**:
```bash
# Check file format
openssl x509 -in my-ca/certs/ca-cert.pem -text -noout

# Fix permissions
chmod 644 my-ca/certs/ca-cert.pem
chmod 400 my-ca/private/ca-key.pem

# Verify PEM format
head -1 my-ca/certs/ca-cert.pem
# Should show: -----BEGIN CERTIFICATE-----
```

### Error: "passphrase incorrect"

**Problem**: Wrong passphrase for CA private key.

**Solution**:
```bash
# Test passphrase
openssl rsa -in my-ca/private/ca-key.pem -check

# If you forgot the passphrase, you need to recreate the CA
# WARNING: This will invalidate all existing certificates!
./scripts/setup-ca.sh
```

### Error: "Subject Alternative Name" not working

**Problem**: SAN not properly configured.

**Solution**:
```bash
# Check generated certificate
openssl x509 -in my-ca/certs/example.com-cert.pem -text -noout | grep -A 5 "Subject Alternative Name"

# Regenerate with proper SANs
./scripts/sign-certificate.sh example.com "DNS:example.com,DNS:*.example.com,IP:192.168.1.100"
```

## Trust Issues

### Browser Shows "Not Secure" Warning

**Problem**: Browser doesn't trust your CA certificate.

**Solution for Chrome/Edge (Linux)**:
```bash
# Copy CA to system store
sudo cp my-ca/certs/ca-cert.pem /usr/local/share/ca-certificates/my-ca.crt
sudo update-ca-certificates

# Chrome: Settings → Privacy and Security → Security → Manage Certificates
# Import ca-cert.pem to "Authorities" tab
```

**Solution for Firefox**:
```
# Firefox has its own certificate store
1. Settings → Privacy & Security → Certificates → View Certificates
2. Authorities → Import
3. Select my-ca/certs/ca-cert.pem
4. Check "Trust this CA to identify websites"
```

**Solution for macOS**:
```bash
# Add to system keychain
sudo security add-trusted-cert -d -r trustRoot \
  -k /Library/Keychains/System.keychain \
  my-ca/certs/ca-cert.pem
```

**Solution for Windows**:
```powershell
# Run as Administrator
Import-Certificate -FilePath "my-ca\certs\ca-cert.pem" -CertStoreLocation Cert:\LocalMachine\Root
```

### curl: SSL certificate problem

**Problem**: curl doesn't trust the certificate.

**Solution**:
```bash
# Use CA file directly
curl --cacert my-ca/certs/ca-cert.pem https://example.com

# Or install system-wide
sudo cp my-ca/certs/ca-cert.pem /usr/local/share/ca-certificates/my-ca.crt
sudo update-ca-certificates

# For macOS
export SSL_CERT_FILE=/etc/ssl/cert.pem
curl https://example.com
```

### Python requests.exceptions.SSLError

**Problem**: Python doesn't trust the certificate.

**Solution**:
```python
import requests
import os

# Option 1: Specify CA bundle
response = requests.get('https://example.com', verify='/path/to/ca-cert.pem')

# Option 2: Set environment variable
os.environ['REQUESTS_CA_BUNDLE'] = '/path/to/ca-cert.pem'
response = requests.get('https://example.com')

# Option 3: Update system certificates and use default
# sudo cp ca-cert.pem /usr/local/share/ca-certificates/
# sudo update-ca-certificates
response = requests.get('https://example.com')
```

### Node.js UNABLE_TO_VERIFY_LEAF_SIGNATURE

**Problem**: Node.js doesn't trust the certificate.

**Solution**:
```bash
# Set environment variable
export NODE_EXTRA_CA_CERTS=/path/to/ca-cert.pem
node app.js

# Or in code
process.env.NODE_TLS_REJECT_UNAUTHORIZED = '0'  # Not recommended for production!
```

Better solution:
```javascript
const https = require('https');
const fs = require('fs');

const agent = new https.Agent({
  ca: fs.readFileSync('/path/to/ca-cert.pem')
});

https.get('https://example.com', { agent }, (res) => {
  // Your code
});
```

### Git: SSL certificate problem

**Problem**: Git doesn't trust the certificate.

**Solution**:
```bash
# Option 1: Configure git to use CA bundle
git config --global http.sslCAInfo /path/to/ca-cert.pem

# Option 2: For specific repository
git config http.sslCAInfo /path/to/ca-cert.pem

# Option 3: Disable SSL verification (NOT RECOMMENDED)
git config --global http.sslVerify false
```

## Kubernetes Issues

### Error: x509: certificate signed by unknown authority

**Problem**: Kubernetes doesn't trust your CA.

**Solution**:
```bash
# Create CA ConfigMap
kubectl create configmap ca-cert \
  --from-file=ca.crt=my-ca/certs/ca-cert.pem \
  -n your-namespace

# Mount in pod
# See examples/kubernetes/README.md for complete examples
```

### Error: tls: failed to verify certificate

**Problem**: Certificate doesn't match the service name.

**Solution**:
```bash
# Check certificate SANs
openssl x509 -in my-ca/certs/example.com-cert.pem -text -noout | grep -A 5 "Subject Alternative Name"

# Regenerate with correct SANs
./scripts/sign-certificate.sh example.com "DNS:example.com,DNS:example.svc.cluster.local"
```

### Secret not found error

**Problem**: TLS secret doesn't exist or wrong namespace.

**Solution**:
```bash
# List secrets
kubectl get secrets -n your-namespace

# Create secret
kubectl create secret tls my-tls-secret \
  --cert=my-ca/certs/example.com-cert.pem \
  --key=my-ca/private/example.com-key.pem \
  -n your-namespace

# Verify secret
kubectl describe secret my-tls-secret -n your-namespace
```

### Ingress returns default backend 404

**Problem**: Ingress not properly configured or certificate issue.

**Solution**:
```bash
# Check ingress
kubectl describe ingress my-ingress -n your-namespace

# Check ingress controller logs
kubectl logs -n ingress-nginx deployment/ingress-nginx-controller

# Verify TLS secret exists and is in correct namespace
kubectl get secret my-tls-secret -n your-namespace
```

## Docker Issues

### Error: x509: certificate signed by unknown authority

**Problem**: Docker doesn't trust your registry's certificate.

**Solution**:
```bash
# For Harbor at harbor.rubikmh.io
sudo mkdir -p /etc/docker/certs.d/harbor.rubikmh.io
sudo cp my-ca/certs/ca-cert.pem /etc/docker/certs.d/harbor.rubikmh.io/ca.crt
sudo systemctl restart docker

# Verify
docker login harbor.rubikmh.io
```

### Docker Compose: certificate verification failed

**Problem**: Container doesn't trust certificates.

**Solution in docker-compose.yml**:
```yaml
services:
  app:
    image: your-app
    volumes:
      - ./ca-cert.pem:/usr/local/share/ca-certificates/ca-cert.crt:ro
    command: sh -c "update-ca-certificates && your-app"
```

### Harbor installation fails with SSL error

**Problem**: Harbor configuration incorrect.

**Solution**:
```yaml
# In harbor.yml
https:
  port: 443
  certificate: /path/to/harbor.rubikmh.io-cert.pem
  private_key: /path/to/harbor.rubikmh.io-key.pem

# Verify files exist and have correct permissions
ls -la /path/to/harbor.rubikmh.io-cert.pem
ls -la /path/to/harbor.rubikmh.io-key.pem
```

## Browser Issues

### Chrome: NET::ERR_CERT_AUTHORITY_INVALID

**Problem**: Chrome doesn't trust your CA.

**Solution**:
```bash
# Linux
sudo cp my-ca/certs/ca-cert.pem /usr/local/share/ca-certificates/my-ca.crt
sudo update-ca-certificates

# Chrome also needs manual import:
# chrome://settings/certificates → Authorities → Import
```

### Firefox: SEC_ERROR_UNKNOWN_ISSUER

**Problem**: Firefox uses its own certificate store.

**Solution**:
```
1. Visit the site and click "Advanced"
2. Click "View Certificate"
3. Or: Settings → Privacy & Security → View Certificates
4. Import ca-cert.pem into "Authorities"
5. Check "Trust this CA to identify websites"
```

### Safari: "This Connection Is Not Private"

**Problem**: macOS doesn't trust your CA.

**Solution**:
```bash
# Add to keychain
sudo security add-trusted-cert -d -r trustRoot \
  -k /Library/Keychains/System.keychain \
  my-ca/certs/ca-cert.pem

# Verify in Keychain Access:
# Keychain Access → System → Certificates
# Find your CA and set to "Always Trust"
```

## SSL/TLS Connection Errors

### Error: certificate has expired

**Problem**: Certificate validity period has passed.

**Solution**:
```bash
# Check expiry
openssl x509 -in my-ca/certs/example.com-cert.pem -noout -dates

# Regenerate certificate
./scripts/sign-certificate.sh example.com

# Update in Kubernetes
kubectl create secret tls example-tls \
  --cert=my-ca/certs/example.com-cert.pem \
  --key=my-ca/private/example.com-key.pem \
  --dry-run=client -o yaml | kubectl apply -f -
```

### Error: certificate is not yet valid

**Problem**: System clock is wrong or certificate created for future date.

**Solution**:
```bash
# Check system time
date

# Sync time (Linux)
sudo ntpdate -s time.nist.gov
# or
sudo timedatectl set-ntp true

# Check certificate validity
openssl x509 -in my-ca/certs/example.com-cert.pem -noout -dates
```

### Error: Hostname mismatch

**Problem**: Certificate doesn't include the hostname you're connecting to.

**Solution**:
```bash
# Check what names are in the certificate
openssl x509 -in my-ca/certs/example.com-cert.pem -noout -text | grep -A 5 "Subject Alternative Name"

# Recreate with correct SANs
./scripts/sign-certificate.sh example.com \
  "DNS:example.com,DNS:www.example.com,DNS:api.example.com,IP:192.168.1.100"
```

## Debugging Tools

### Verify Certificate Chain

```bash
# Verify certificate against CA
openssl verify -CAfile my-ca/certs/ca-cert.pem my-ca/certs/example.com-cert.pem

# Show certificate details
./scripts/view-certificate.sh my-ca/certs/example.com-cert.pem
```

### Test SSL Connection

```bash
# Test with openssl
openssl s_client -connect example.com:443 -CAfile my-ca/certs/ca-cert.pem

# Test with curl
curl -v --cacert my-ca/certs/ca-cert.pem https://example.com

# Test specific TLS version
openssl s_client -connect example.com:443 -tls1_2 -CAfile my-ca/certs/ca-cert.pem
```

### Check Certificate in Kubernetes

```bash
# View certificate in secret
kubectl get secret example-tls -n your-namespace -o jsonpath='{.data.tls\.crt}' | \
  base64 -d | \
  openssl x509 -text -noout

# Test from inside cluster
kubectl run -it --rm debug --image=nicolaka/netshoot --restart=Never -- bash
curl -v --cacert /path/to/ca.crt https://service.namespace.svc.cluster.local
```

### Enable Debug Logging

#### Nginx Ingress Controller
```bash
# Edit ingress controller deployment
kubectl edit deployment ingress-nginx-controller -n ingress-nginx

# Add these args:
- --v=3
- --enable-ssl-passthrough
```

#### Docker Daemon
```json
{
  "debug": true,
  "log-level": "debug"
}
```

```bash
sudo systemctl restart docker
sudo journalctl -u docker -f
```

## Common Gotchas

1. **File Permissions**: Private keys should be `chmod 400`, certificates `chmod 644`
2. **Wrong Namespace**: Secrets must be in the same namespace as the pod using them
3. **Certificate vs Fullchain**: Some applications need the fullchain (cert + CA)
4. **Case Sensitivity**: DNS names in certificates are case-insensitive, but file paths aren't
5. **Wildcard Limitations**: `*.example.com` matches `api.example.com` but NOT `example.com`
6. **IP Addresses**: Must be in SAN as `IP:192.168.1.100`, not as DNS entries

## Getting Help

If you're still stuck:

1. Check the logs of the application/service
2. Use `openssl s_client` to test the connection
3. Verify certificate contents with `view-certificate.sh`
4. Check file permissions and ownership
5. Review the examples in `examples/` directory

For more help, open an issue on GitHub: https://github.com/RubikMH/self-signed-ca/issues
