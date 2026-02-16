#!/bin/bash

# Certificate Signing Script
# Author: RubikMH
# Description: Sign server certificates using your CA

set -e

# Color codes
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

# Configuration
CA_DIR="${CA_DIR:-$HOME/my-ca}"
SERVER_KEY_SIZE="${SERVER_KEY_SIZE:-2048}"
CERT_DAYS="${CERT_DAYS:-375}"

print_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

print_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

usage() {
    echo "Usage: $0 <domain> [SANs]"
    echo ""
    echo "Arguments:"
    echo "  domain    - The primary domain name (e.g., example.com)"
    echo "  SANs      - Optional: Subject Alternative Names"
    echo ""
    echo "Examples:"
    echo "  $0 example.com"
    echo "  $0 example.com 'DNS:*.example.com,DNS:api.example.com'"
    echo "  $0 gitlab.rubikmh.io 'DNS:gitlab.rubikmh.io,DNS:registry.gitlab.rubikmh.io,IP:192.168.1.100'"
    echo ""
    exit 1
}

check_ca_exists() {
    if [ ! -f "$CA_DIR/certs/ca-cert.pem" ]; then
        print_error "CA not found at $CA_DIR"
        print_info "Run setup-ca.sh first to create the CA"
        exit 1
    fi
    
    if [ ! -f "$CA_DIR/private/ca-key.pem" ]; then
        print_error "CA private key not found"
        exit 1
    fi
}

generate_server_key() {
    local domain=$1
    
    print_info "Generating private key for $domain..."
    
    openssl genrsa -out "$CA_DIR/private/${domain}-key.pem" "$SERVER_KEY_SIZE"
    chmod 400 "$CA_DIR/private/${domain}-key.pem"
    
    print_info "✓ Private key generated"
}

create_csr_config() {
    local domain=$1
    local sans=$2
    local config_file="$CA_DIR/csr/${domain}.cnf"
    
    cat > "$config_file" << EOF
[req]
default_bits       = $SERVER_KEY_SIZE
distinguished_name = req_distinguished_name
req_extensions     = req_ext
prompt             = no

[req_distinguished_name]
C  = IR
ST = Tehran
L  = Tehran
O  = Rubik's Infrastructure
OU = DevOps
CN = $domain

[req_ext]
subjectAltName = @alt_names

[alt_names]
DNS.1 = $domain
EOF

    # Add additional SANs if provided
    if [ -n "$sans" ]; then
        echo "$sans" | tr ',' '\n' | awk '{print $1}' | while IFS= read -r san; do
            if [[ $san == DNS:* ]]; then
                local count=$(grep -c "^DNS\." "$config_file" || echo 0)
                count=$((count + 1))
                echo "DNS.$count = ${san#DNS:}" >> "$config_file"
            elif [[ $san == IP:* ]]; then
                local count=$(grep -c "^IP\." "$config_file" || echo 0)
                count=$((count + 1))
                echo "IP.$count = ${san#IP:}" >> "$config_file"
            fi
        done
    fi
    
    echo "$config_file"
}

generate_csr() {
    local domain=$1
    local sans=$2
    
    print_info "Creating certificate signing request..."
    
    local config_file=$(create_csr_config "$domain" "$sans")
    
    openssl req -new \
        -key "$CA_DIR/private/${domain}-key.pem" \
        -out "$CA_DIR/csr/${domain}.csr" \
        -config "$config_file"
    
    print_info "✓ CSR created"
}

sign_certificate() {
    local domain=$1
    
    print_info "Signing certificate with CA..."
    print_warn "You will be prompted for the CA passphrase"
    echo ""
    
    # Create extensions file for SAN
    cat > "$CA_DIR/csr/${domain}-ext.cnf" << EOF
basicConstraints = CA:FALSE
nsCertType = server
nsComment = "OpenSSL Generated Server Certificate"
subjectKeyIdentifier = hash
authorityKeyIdentifier = keyid,issuer:always
keyUsage = critical, digitalSignature, keyEncipherment
extendedKeyUsage = serverAuth
EOF

    # Add SANs from CSR
    if openssl req -in "$CA_DIR/csr/${domain}.csr" -noout -text | grep -A 1 "Subject Alternative Name" > /dev/null; then
        echo "subjectAltName = @alt_names" >> "$CA_DIR/csr/${domain}-ext.cnf"
        echo "" >> "$CA_DIR/csr/${domain}-ext.cnf"
        echo "[alt_names]" >> "$CA_DIR/csr/${domain}-ext.cnf"
        openssl req -in "$CA_DIR/csr/${domain}.csr" -noout -text | \
            grep -A 100 "Subject Alternative Name" | \
            grep "DNS:" | \
            sed 's/DNS://g' | \
            sed 's/,//g' | \
            awk '{for(i=1;i<=NF;i++) print "DNS."i" = "$i}' >> "$CA_DIR/csr/${domain}-ext.cnf"
        openssl req -in "$CA_DIR/csr/${domain}.csr" -noout -text | \
            grep -A 100 "Subject Alternative Name" | \
            grep "IP Address:" | \
            sed 's/IP Address://g' | \
            sed 's/,//g' | \
            awk '{for(i=1;i<=NF;i++) print "IP."i" = "$i}' >> "$CA_DIR/csr/${domain}-ext.cnf"
    fi
    
    openssl ca -config "$CA_DIR/openssl-ca.cnf" \
        -extensions server_cert \
        -extfile "$CA_DIR/csr/${domain}-ext.cnf" \
        -days "$CERT_DAYS" \
        -notext \
        -md sha256 \
        -in "$CA_DIR/csr/${domain}.csr" \
        -out "$CA_DIR/certs/${domain}-cert.pem"
    
    chmod 444 "$CA_DIR/certs/${domain}-cert.pem"
    
    print_info "✓ Certificate signed successfully"
}

verify_certificate() {
    local domain=$1
    
    print_info "Verifying certificate..."
    echo ""
    
    # Verify against CA
    openssl verify -CAfile "$CA_DIR/certs/ca-cert.pem" "$CA_DIR/certs/${domain}-cert.pem"
    
    echo ""
    echo "Certificate details:"
    openssl x509 -noout -text -in "$CA_DIR/certs/${domain}-cert.pem" | grep -A 2 "Subject:"
    openssl x509 -noout -text -in "$CA_DIR/certs/${domain}-cert.pem" | grep -A 1 "Validity"
    openssl x509 -noout -text -in "$CA_DIR/certs/${domain}-cert.pem" | grep -A 10 "Subject Alternative Name" || true
    
    print_info "✓ Certificate verified"
}

create_fullchain() {
    local domain=$1
    
    print_info "Creating fullchain certificate..."
    
    cat "$CA_DIR/certs/${domain}-cert.pem" "$CA_DIR/certs/ca-cert.pem" > "$CA_DIR/certs/${domain}-fullchain.pem"
    chmod 444 "$CA_DIR/certs/${domain}-fullchain.pem"
    
    print_info "✓ Fullchain created"
}

print_summary() {
    local domain=$1
    
    echo ""
    echo "╔═══════════════════════════════════════════════════════╗"
    echo "║        Certificate Generated Successfully!            ║"
    echo "╚═══════════════════════════════════════════════════════╝"
    echo ""
    echo "Certificate files for: $domain"
    echo ""
    echo "  • Private Key:  $CA_DIR/private/${domain}-key.pem"
    echo "  • Certificate:  $CA_DIR/certs/${domain}-cert.pem"
    echo "  • Fullchain:    $CA_DIR/certs/${domain}-fullchain.pem"
    echo "  • CA Cert:      $CA_DIR/certs/ca-cert.pem"
    echo ""
    echo "Kubernetes TLS Secret:"
    echo "  kubectl create secret tls ${domain}-tls \\"
    echo "    --cert=$CA_DIR/certs/${domain}-cert.pem \\"
    echo "    --key=$CA_DIR/private/${domain}-key.pem \\"
    echo "    -n your-namespace"
    echo ""
    echo "Nginx/Apache configuration:"
    echo "  SSLCertificateFile      $CA_DIR/certs/${domain}-cert.pem"
    echo "  SSLCertificateKeyFile   $CA_DIR/private/${domain}-key.pem"
    echo "  SSLCertificateChainFile $CA_DIR/certs/ca-cert.pem"
    echo ""
}

main() {
    if [ $# -lt 1 ]; then
        usage
    fi
    
    local domain=$1
    local sans=${2:-""}
    
    print_info "Signing certificate for: $domain"
    
    check_ca_exists
    
    # Check if certificate already exists
    if [ -f "$CA_DIR/certs/${domain}-cert.pem" ]; then
        print_warn "Certificate for $domain already exists"
        read -p "Do you want to recreate it? (yes/no): " confirm
        if [ "$confirm" != "yes" ]; then
            print_info "Cancelled"
            exit 0
        fi
    fi
    
    generate_server_key "$domain"
    generate_csr "$domain" "$sans"
    sign_certificate "$domain"
    verify_certificate "$domain"
    create_fullchain "$domain"
    print_summary "$domain"
}

main "$@"
