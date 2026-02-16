# Certificate Management Guide

Best practices and procedures for managing your Certificate Authority and certificates.

## Table of Contents

1. [Certificate Lifecycle](#certificate-lifecycle)
2. [Renewal Procedures](#renewal-procedures)
3. [Backup and Recovery](#backup-and-recovery)
4. [Security Best Practices](#security-best-practices)
5. [Monitoring and Alerts](#monitoring-and-alerts)
6. [Certificate Inventory](#certificate-inventory)

## Certificate Lifecycle

### Certificate States

1. **Pending**: CSR created, awaiting signature
2. **Valid**: Currently active and trusted
3. **Expiring**: Within 30 days of expiration
4. **Expired**: Past validity period
5. **Revoked**: Manually revoked before expiration

### Typical Lifecycle

```
Generate Key → Create CSR → Sign Certificate → Deploy → Monitor → Renew/Revoke
```

### Default Validity Periods

- **CA Certificate**: 10 years (3650 days)
- **Server Certificates**: 375 days (13 months)
- **Client Certificates**: 365 days (1 year)

These can be customized in the configuration.

## Renewal Procedures

### Check Certificate Expiration

```bash
# Check single certificate
openssl x509 -in my-ca/certs/example.com-cert.pem -noout -enddate

# Check all certificates
find my-ca/certs -name "*-cert.pem" -exec sh -c \
  'echo "{}:" && openssl x509 -in "{}" -noout -enddate' \;

# Get expiration date in readable format
openssl x509 -in my-ca/certs/example.com-cert.pem -noout -dates
```

### Renewal Script

Create `scripts/renew-certificate.sh`:

```bash
#!/bin/bash

CA_DIR="${CA_DIR:-$HOME/my-ca}"
DAYS_BEFORE_EXPIRY=30

for cert in $CA_DIR/certs/*-cert.pem; do
    if [ -f "$cert" ]; then
        # Get expiration date
        exp_date=$(openssl x509 -in "$cert" -noout -enddate | cut -d= -f2)
        exp_epoch=$(date -d "$exp_date" +%s)
        now_epoch=$(date +%s)
        days_left=$(( ($exp_epoch - $now_epoch) / 86400 ))
        
        domain=$(basename "$cert" -cert.pem)
        
        if [ $days_left -lt $DAYS_BEFORE_EXPIRY ]; then
            echo "Certificate for $domain expires in $days_left days"
            echo "Renewing..."
            
            # Regenerate certificate
            ./scripts/sign-certificate.sh "$domain"
            
            echo "Certificate renewed for $domain"
        else
            echo "Certificate for $domain is valid for $days_left days"
        fi
    fi
done
```

### Automated Renewal with Cron

```bash
# Add to crontab
crontab -e

# Check certificates weekly and renew if needed
0 0 * * 0 /path/to/self-signed-ca/scripts/renew-certificates.sh >> /var/log/cert-renewal.log 2>&1
```

### Renew CA Certificate

**WARNING**: Renewing the CA certificate requires updating all systems that trust it.

```bash
# Backup current CA
cp -r ~/my-ca ~/my-ca-backup-$(date +%Y%m%d)

# Generate new CA certificate (keep same private key)
cd ~/my-ca
openssl req -config openssl-ca.cnf \
    -key private/ca-key.pem \
    -new -x509 -days 3650 -sha256 \
    -extensions v3_ca \
    -out certs/ca-cert-new.pem

# Test the new CA certificate
openssl x509 -noout -text -in certs/ca-cert-new.pem

# After verification, replace
mv certs/ca-cert.pem certs/ca-cert-old.pem
mv certs/ca-cert-new.pem certs/ca-cert.pem
```

## Backup and Recovery

### What to Backup

**Critical (Encrypted)**:
- `private/ca-key.pem` - CA private key
- `private/*-key.pem` - All server private keys
- `openssl-ca.cnf` - Configuration
- `index.txt` - Certificate database
- `serial` - Serial number tracker

**Important**:
- `certs/ca-cert.pem` - CA certificate
- `certs/*-cert.pem` - All signed certificates

### Backup Script

```bash
#!/bin/bash
# backup-ca.sh

CA_DIR="$HOME/my-ca"
BACKUP_DIR="$HOME/ca-backups"
BACKUP_DATE=$(date +%Y%m%d-%H%M%S)
BACKUP_NAME="ca-backup-$BACKUP_DATE"

# Create backup directory
mkdir -p "$BACKUP_DIR"

# Create encrypted backup
tar czf - "$CA_DIR" | \
    gpg --symmetric \
        --cipher-algo AES256 \
        --armor \
        --output "$BACKUP_DIR/$BACKUP_NAME.tar.gz.gpg"

echo "Backup created: $BACKUP_DIR/$BACKUP_NAME.tar.gz.gpg"

# Keep only last 10 backups
cd "$BACKUP_DIR"
ls -t ca-backup-*.tar.gz.gpg | tail -n +11 | xargs -r rm

# Verify backup
gpg --decrypt "$BACKUP_DIR/$BACKUP_NAME.tar.gz.gpg" | tar tzf - > /dev/null
if [ $? -eq 0 ]; then
    echo "Backup verified successfully"
else
    echo "ERROR: Backup verification failed"
    exit 1
fi
```

### Automated Backups

```bash
# Add to crontab
crontab -e

# Daily backups at 2 AM
0 2 * * * /path/to/scripts/backup-ca.sh >> /var/log/ca-backup.log 2>&1

# Weekly backups to remote location
0 3 * * 0 /path/to/scripts/backup-ca.sh && \
    rsync -avz ~/ca-backups/ user@backup-server:/backups/ca/ >> /var/log/ca-backup.log 2>&1
```

### Restore from Backup

```bash
#!/bin/bash
# restore-ca.sh

BACKUP_FILE="$1"

if [ -z "$BACKUP_FILE" ]; then
    echo "Usage: $0 <backup-file.tar.gz.gpg>"
    exit 1
fi

# Decrypt and extract
gpg --decrypt "$BACKUP_FILE" | tar xzf -

echo "CA restored from backup"
echo "Verify with: ls -la my-ca/"
```

### Offsite Backup

```bash
# Encrypt and upload to S3-compatible storage (MinIO/Anahita)
#!/bin/bash

BACKUP_FILE="ca-backup-$(date +%Y%m%d).tar.gz.gpg"
S3_BUCKET="s3://backups/ca/"

# Create encrypted backup
tar czf - ~/my-ca | gpg --symmetric --cipher-algo AES256 --output "/tmp/$BACKUP_FILE"

# Upload to MinIO (Anahita)
mc cp "/tmp/$BACKUP_FILE" minio-anahita/ca-backups/

# Cleanup
rm "/tmp/$BACKUP_FILE"
```

## Security Best Practices

### CA Private Key Protection

1. **Strong Passphrase**: Use at least 20 characters, mixed case, numbers, symbols
2. **Encrypted Storage**: Store on encrypted filesystem
3. **Limited Access**: `chmod 400`, owned by specific user
4. **Offline Storage**: Consider keeping CA key on offline media
5. **HSM**: For production, consider Hardware Security Module

### Private Key Passphrase Management

```bash
# Change CA passphrase
openssl rsa -aes256 \
    -in my-ca/private/ca-key.pem \
    -out my-ca/private/ca-key-new.pem

# Verify new key
openssl rsa -in my-ca/private/ca-key-new.pem -check

# Replace
mv my-ca/private/ca-key.pem my-ca/private/ca-key-old.pem
mv my-ca/private/ca-key-new.pem my-ca/private/ca-key.pem
chmod 400 my-ca/private/ca-key.pem

# Secure delete old key
shred -vfz -n 10 my-ca/private/ca-key-old.pem
```

### Certificate Storage

```bash
# Proper permissions
find my-ca/private -type f -exec chmod 400 {} \;
find my-ca/certs -type f -exec chmod 644 {} \;
chmod 700 my-ca/private
chmod 755 my-ca/certs

# Ownership
chown -R $USER:$USER my-ca
```

### Audit Logging

```bash
# Log all certificate operations
LOG_FILE="/var/log/ca-operations.log"

log_operation() {
    echo "[$(date +'%Y-%m-%d %H:%M:%S')] $1" >> "$LOG_FILE"
}

# Add to scripts
log_operation "Certificate signed for domain: $DOMAIN by user: $USER"
log_operation "Certificate revoked: $CERT_FILE by user: $USER"
```

## Monitoring and Alerts

### Certificate Expiration Monitoring Script

```bash
#!/bin/bash
# check-cert-expiry.sh

CA_DIR="$HOME/my-ca"
WARN_DAYS=30
ALERT_DAYS=7
EMAIL="admin@rubikmh.io"

for cert in $CA_DIR/certs/*-cert.pem; do
    if [ -f "$cert" ]; then
        domain=$(basename "$cert" -cert.pem)
        exp_date=$(openssl x509 -in "$cert" -noout -enddate | cut -d= -f2)
        exp_epoch=$(date -d "$exp_date" +%s)
        now_epoch=$(date +%s)
        days_left=$(( ($exp_epoch - $now_epoch) / 86400 ))
        
        if [ $days_left -lt 0 ]; then
            echo "EXPIRED: $domain expired $((days_left * -1)) days ago"
            # Send alert email
        elif [ $days_left -lt $ALERT_DAYS ]; then
            echo "CRITICAL: $domain expires in $days_left days"
            # Send critical alert
        elif [ $days_left -lt $WARN_DAYS ]; then
            echo "WARNING: $domain expires in $days_left days"
            # Send warning
        else
            echo "OK: $domain valid for $days_left days"
        fi
    fi
done
```

### Prometheus Exporter

```python
#!/usr/bin/env python3
# cert-exporter.py

from prometheus_client import start_http_server, Gauge
import time
from datetime import datetime
from OpenSSL import crypto
import glob
import os

# Metrics
cert_expiry_days = Gauge('ssl_certificate_expiry_days', 
                         'Days until certificate expiry', 
                         ['domain'])

CA_DIR = os.path.expanduser('~/my-ca')

def check_certificates():
    for cert_file in glob.glob(f'{CA_DIR}/certs/*-cert.pem'):
        with open(cert_file, 'rb') as f:
            cert = crypto.load_certificate(crypto.FILETYPE_PEM, f.read())
            
        exp_date = datetime.strptime(
            cert.get_notAfter().decode('ascii'),
            '%Y%m%d%H%M%SZ'
        )
        days_left = (exp_date - datetime.now()).days
        
        domain = os.path.basename(cert_file).replace('-cert.pem', '')
        cert_expiry_days.labels(domain=domain).set(days_left)

if __name__ == '__main__':
    start_http_server(8000)
    while True:
        check_certificates()
        time.sleep(3600)  # Check hourly
```

### Kubernetes CronJob for Monitoring

```yaml
apiVersion: batch/v1
kind: CronJob
metadata:
  name: cert-expiry-check
  namespace: monitoring
spec:
  schedule: "0 */6 * * *"  # Every 6 hours
  jobTemplate:
    spec:
      template:
        spec:
          containers:
          - name: cert-checker
            image: alpine:latest
            command:
            - sh
            - -c
            - |
              apk add openssl
              for cert in /certs/*.pem; do
                domain=$(basename $cert .pem)
                days=$(( ($(date -d "$(openssl x509 -in $cert -noout -enddate | cut -d= -f2)" +%s) - $(date +%s)) / 86400 ))
                echo "$domain: $days days remaining"
                if [ $days -lt 30 ]; then
                  echo "WARNING: Certificate expires soon!"
                fi
              done
            volumeMounts:
            - name: certificates
              mountPath: /certs
          volumes:
          - name: certificates
            configMap:
              name: all-certificates
          restartPolicy: OnFailure
```

## Certificate Inventory

### Maintain Certificate Database

```bash
# List all certificates
cat > list-certificates.sh << 'EOF'
#!/bin/bash

CA_DIR="$HOME/my-ca"

echo "CA Certificate Inventory"
echo "========================"
echo ""

printf "%-30s %-15s %-15s %-10s\n" "Domain" "Issued" "Expires" "Days Left"
printf "%-30s %-15s %-15s %-10s\n" "------" "------" "-------" "---------"

for cert in $CA_DIR/certs/*-cert.pem; do
    if [ -f "$cert" ]; then
        domain=$(basename "$cert" -cert.pem)
        issued=$(openssl x509 -in "$cert" -noout -startdate | cut -d= -f2 | cut -d' ' -f1,2,4)
        expires=$(openssl x509 -in "$cert" -noout -enddate | cut -d= -f2 | cut -d' ' -f1,2,4)
        
        exp_epoch=$(date -d "$(openssl x509 -in "$cert" -noout -enddate | cut -d= -f2)" +%s)
        now_epoch=$(date +%s)
        days_left=$(( ($exp_epoch - $now_epoch) / 86400 ))
        
        printf "%-30s %-15s %-15s %-10s\n" "$domain" "$issued" "$expires" "$days_left"
    fi
done
EOF

chmod +x list-certificates.sh
./list-certificates.sh
```

### Export to CSV

```bash
#!/bin/bash
# export-cert-inventory.sh

CA_DIR="$HOME/my-ca"
OUTPUT="cert-inventory-$(date +%Y%m%d).csv"

echo "Domain,Serial,Issued,Expires,Days Remaining,Subject,SANs" > "$OUTPUT"

for cert in $CA_DIR/certs/*-cert.pem; do
    if [ -f "$cert" ]; then
        domain=$(basename "$cert" -cert.pem)
        serial=$(openssl x509 -in "$cert" -noout -serial | cut -d= -f2)
        issued=$(openssl x509 -in "$cert" -noout -startdate | cut -d= -f2)
        expires=$(openssl x509 -in "$cert" -noout -enddate | cut -d= -f2)
        subject=$(openssl x509 -in "$cert" -noout -subject | cut -d= -f2-)
        sans=$(openssl x509 -in "$cert" -noout -text | grep -A1 "Subject Alternative Name" | tail -1 | tr -d ' ')
        
        exp_epoch=$(date -d "$expires" +%s)
        now_epoch=$(date +%s)
        days_left=$(( ($exp_epoch - $now_epoch) / 86400 ))
        
        echo "\"$domain\",\"$serial\",\"$issued\",\"$expires\",$days_left,\"$subject\",\"$sans\"" >> "$OUTPUT"
    fi
done

echo "Inventory exported to: $OUTPUT"
```

## Best Practices Summary

1. ✅ **Regular Backups**: Daily automated backups with offsite storage
2. ✅ **Monitor Expiration**: Check certificates weekly, alert 30 days before expiry
3. ✅ **Secure Storage**: Encrypted backups, proper permissions, limited access
4. ✅ **Document Everything**: Maintain inventory, log operations
5. ✅ **Test Recovery**: Regularly test backup restoration
6. ✅ **Rotate Passphrases**: Change CA passphrase annually
7. ✅ **Audit Access**: Log who accessed/modified certificates
8. ✅ **Short Validity**: Use 375 days max for server certificates
9. ✅ **Automation**: Automate renewal and monitoring
10. ✅ **Disaster Recovery**: Document recovery procedures

For more information, see the troubleshooting guide and examples.
