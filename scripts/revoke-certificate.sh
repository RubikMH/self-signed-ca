#!/bin/bash

# Certificate Revocation Script
# Author: RubikMH
# Description: Revoke certificates and update CRL

set -e

# Color codes
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

CA_DIR="${CA_DIR:-$HOME/my-ca}"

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
    echo "Usage: $0 <certificate-file>"
    echo ""
    echo "Example:"
    echo "  $0 $CA_DIR/certs/example.com-cert.pem"
    echo ""
    exit 1
}

check_ca_exists() {
    if [ ! -f "$CA_DIR/certs/ca-cert.pem" ]; then
        print_error "CA not found at $CA_DIR"
        exit 1
    fi
}

revoke_certificate() {
    local cert_file=$1
    
    if [ ! -f "$cert_file" ]; then
        print_error "Certificate file not found: $cert_file"
        exit 1
    fi
    
    print_info "Revoking certificate: $cert_file"
    print_warn "You will be prompted for the CA passphrase"
    echo ""
    
    openssl ca -config "$CA_DIR/openssl-ca.cnf" \
        -revoke "$cert_file"
    
    print_info "✓ Certificate revoked"
}

generate_crl() {
    print_info "Generating Certificate Revocation List (CRL)..."
    print_warn "You will be prompted for the CA passphrase"
    echo ""
    
    openssl ca -config "$CA_DIR/openssl-ca.cnf" \
        -gencrl \
        -out "$CA_DIR/crl/ca-crl.pem"
    
    chmod 444 "$CA_DIR/crl/ca-crl.pem"
    
    print_info "✓ CRL generated"
}

verify_revocation() {
    local cert_file=$1
    
    print_info "Verifying revocation status..."
    echo ""
    
    # Extract serial number
    local serial=$(openssl x509 -in "$cert_file" -noout -serial | cut -d= -f2)
    
    echo "Certificate Serial: $serial"
    
    # Check in index.txt
    if grep -q "^R.*$serial" "$CA_DIR/index.txt"; then
        print_info "✓ Certificate is marked as REVOKED in database"
    else
        print_warn "Certificate not found in revocation database"
    fi
}

print_summary() {
    echo ""
    echo "╔═══════════════════════════════════════════════════════╗"
    echo "║       Certificate Revoked Successfully!               ║"
    echo "╚═══════════════════════════════════════════════════════╝"
    echo ""
    echo "CRL Location: $CA_DIR/crl/ca-crl.pem"
    echo ""
    echo "To distribute the CRL:"
    echo "  • Publish to web server: sudo cp $CA_DIR/crl/ca-crl.pem /var/www/html/ca-crl.pem"
    echo "  • Update Nginx/Apache to serve CRL"
    echo ""
    echo "To verify a certificate against CRL:"
    echo "  openssl verify -crl_check -CAfile $CA_DIR/certs/ca-cert.pem \\"
    echo "    -CRLfile $CA_DIR/crl/ca-crl.pem certificate.pem"
    echo ""
}

main() {
    if [ $# -lt 1 ]; then
        usage
    fi
    
    local cert_file=$1
    
    check_ca_exists
    
    # Confirm revocation
    echo ""
    print_warn "WARNING: This will permanently revoke the certificate!"
    read -p "Are you sure you want to revoke this certificate? (yes/no): " confirm
    
    if [ "$confirm" != "yes" ]; then
        print_info "Revocation cancelled"
        exit 0
    fi
    
    revoke_certificate "$cert_file"
    generate_crl
    verify_revocation "$cert_file"
    print_summary
}

main "$@"
