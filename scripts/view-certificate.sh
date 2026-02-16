#!/bin/bash

# Certificate Viewer Script
# Author: RubikMH
# Description: View certificate details in a readable format

set -e

# Color codes
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

print_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

print_header() {
    echo -e "${BLUE}$1${NC}"
}

usage() {
    echo "Usage: $0 <certificate-file>"
    echo ""
    echo "Examples:"
    echo "  $0 ~/my-ca/certs/ca-cert.pem"
    echo "  $0 ~/my-ca/certs/example.com-cert.pem"
    echo ""
    exit 1
}

view_certificate() {
    local cert_file=$1
    
    if [ ! -f "$cert_file" ]; then
        echo -e "${RED}[ERROR]${NC} Certificate file not found: $cert_file"
        exit 1
    fi
    
    echo ""
    echo "╔═══════════════════════════════════════════════════════╗"
    echo "║            Certificate Information                    ║"
    echo "╚═══════════════════════════════════════════════════════╝"
    echo ""
    
    # Basic info
    print_header "📄 Subject:"
    openssl x509 -noout -subject -in "$cert_file" | sed 's/subject=/  /'
    
    echo ""
    print_header "🏢 Issuer:"
    openssl x509 -noout -issuer -in "$cert_file" | sed 's/issuer=/  /'
    
    echo ""
    print_header "📅 Validity:"
    openssl x509 -noout -dates -in "$cert_file" | sed 's/^/  /'
    
    echo ""
    print_header "🔢 Serial Number:"
    openssl x509 -noout -serial -in "$cert_file" | sed 's/serial=/  /'
    
    echo ""
    print_header "🔐 Signature Algorithm:"
    openssl x509 -noout -text -in "$cert_file" | grep "Signature Algorithm" | head -1 | sed 's/^/  /'
    
    echo ""
    print_header "🌐 Subject Alternative Names:"
    if openssl x509 -noout -text -in "$cert_file" | grep -A 1 "Subject Alternative Name" > /dev/null; then
        openssl x509 -noout -text -in "$cert_file" | grep -A 1 "Subject Alternative Name" | tail -1 | sed 's/^/  /'
    else
        echo "  None"
    fi
    
    echo ""
    print_header "🎯 Key Usage:"
    if openssl x509 -noout -text -in "$cert_file" | grep -A 1 "X509v3 Key Usage" > /dev/null; then
        openssl x509 -noout -text -in "$cert_file" | grep -A 1 "X509v3 Key Usage" | tail -1 | sed 's/^/  /'
    else
        echo "  Not specified"
    fi
    
    echo ""
    print_header "🔑 Public Key:"
    openssl x509 -noout -text -in "$cert_file" | grep "Public-Key:" | sed 's/^/  /'
    
    echo ""
    print_header "🏛️ Is CA Certificate:"
    if openssl x509 -noout -text -in "$cert_file" | grep "CA:TRUE" > /dev/null; then
        echo "  Yes"
    else
        echo "  No"
    fi
    
    echo ""
    print_header "📊 Fingerprints:"
    echo "  SHA256:"
    openssl x509 -noout -fingerprint -sha256 -in "$cert_file" | sed 's/SHA256 Fingerprint=/    /'
    echo "  SHA1:"
    openssl x509 -noout -fingerprint -sha1 -in "$cert_file" | sed 's/SHA1 Fingerprint=/    /'
    
    echo ""
    echo "═══════════════════════════════════════════════════════"
    echo ""
}

verify_certificate() {
    local cert_file=$1
    local ca_file="${2:-}"
    
    if [ -z "$ca_file" ]; then
        # Try to find CA cert
        local cert_dir=$(dirname "$cert_file")
        if [ -f "$cert_dir/ca-cert.pem" ]; then
            ca_file="$cert_dir/ca-cert.pem"
        elif [ -f "$HOME/my-ca/certs/ca-cert.pem" ]; then
            ca_file="$HOME/my-ca/certs/ca-cert.pem"
        fi
    fi
    
    if [ -n "$ca_file" ] && [ -f "$ca_file" ]; then
        print_header "✅ Verification:"
        openssl verify -CAfile "$ca_file" "$cert_file" | sed 's/^/  /'
        echo ""
    fi
}

main() {
    if [ $# -lt 1 ]; then
        usage
    fi
    
    local cert_file=$1
    local ca_file="${2:-}"
    
    view_certificate "$cert_file"
    verify_certificate "$cert_file" "$ca_file"
}

main "$@"
