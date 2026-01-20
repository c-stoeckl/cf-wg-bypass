#!/usr/bin/env bash
set -euo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Project paths
PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TERRAFORM_DIR="${PROJECT_DIR}/terraform"
CONFIG_DIR="/usr/local/etc/wireguard"
CONFIG_FILE="${CONFIG_DIR}/cf-bypass.conf"
CLIENT_PRIVATE_KEY_FILE="${CONFIG_DIR}/client_private.key"
CLIENT_PUBLIC_KEY_FILE="${CONFIG_DIR}/client_public.key"

echo -e "${GREEN}WireGuard Client Configuration Generator${NC}"
echo "========================================="
echo

# Check prerequisites
if ! command -v wg &> /dev/null; then
    echo -e "${RED}Error: WireGuard (wg) is not installed${NC}"
    exit 1
fi

if ! command -v terraform &> /dev/null; then
    echo -e "${RED}Error: Terraform is not installed${NC}"
    exit 1
fi

# Create config directory if it doesn't exist
echo "Creating config directory..."
sudo mkdir -p "${CONFIG_DIR}"

# Generate client keys if they don't exist
if [[ ! -f "${CLIENT_PRIVATE_KEY_FILE}" ]]; then
    echo "Generating client keypair..."
    CLIENT_PRIVATE_KEY=$(wg genkey)
    CLIENT_PUBLIC_KEY=$(echo "${CLIENT_PRIVATE_KEY}" | wg pubkey)

    echo "${CLIENT_PRIVATE_KEY}" | sudo tee "${CLIENT_PRIVATE_KEY_FILE}" > /dev/null
    echo "${CLIENT_PUBLIC_KEY}" | sudo tee "${CLIENT_PUBLIC_KEY_FILE}" > /dev/null

    sudo chmod 600 "${CLIENT_PRIVATE_KEY_FILE}"
    sudo chmod 644 "${CLIENT_PUBLIC_KEY_FILE}"

    echo -e "${GREEN}✓ Client keypair generated${NC}"
else
    echo "Using existing client keypair..."
    CLIENT_PRIVATE_KEY=$(sudo cat "${CLIENT_PRIVATE_KEY_FILE}")
    CLIENT_PUBLIC_KEY=$(sudo cat "${CLIENT_PUBLIC_KEY_FILE}")
    echo -e "${GREEN}✓ Client keypair loaded${NC}"
fi

# Get server endpoint from Terraform
echo "Fetching server details from Terraform..."
cd "${TERRAFORM_DIR}"

if [[ ! -f "terraform.tfstate" ]]; then
    echo -e "${RED}Error: Terraform state not found. Run 'terraform apply' first.${NC}"
    exit 1
fi

SERVER_ENDPOINT=$(terraform output -raw wireguard_endpoint 2>/dev/null || true)
if [[ -z "${SERVER_ENDPOINT}" ]]; then
    echo -e "${RED}Error: Could not get server endpoint from Terraform${NC}"
    exit 1
fi
echo -e "${GREEN}✓ Server endpoint: ${SERVER_ENDPOINT}${NC}"

# Get server public key from Ansible output
echo "Fetching server public key..."
SERVER_PUBLIC_KEY_FILE="${PROJECT_DIR}/.server_public_key"
if [[ ! -f "${SERVER_PUBLIC_KEY_FILE}" ]]; then
    echo -e "${RED}Error: Server public key not found. Run Ansible playbook first.${NC}"
    exit 1
fi
SERVER_PUBLIC_KEY=$(cat "${SERVER_PUBLIC_KEY_FILE}")
echo -e "${GREEN}✓ Server public key loaded${NC}"

# Fetch Cloudflare IP ranges
echo "Fetching Cloudflare IP ranges..."
CF_IPV4_RANGES=$(curl -s https://www.cloudflare.com/ips-v4)
CF_IPV6_RANGES=$(curl -s https://www.cloudflare.com/ips-v6)

if [[ -z "${CF_IPV4_RANGES}" ]]; then
    echo -e "${RED}Error: Could not fetch Cloudflare IPv4 ranges${NC}"
    exit 1
fi
echo -e "${GREEN}✓ Cloudflare IP ranges fetched${NC}"

# Format AllowedIPs (comma-separated list)
ALLOWED_IPS=$(echo "${CF_IPV4_RANGES}" | tr '\n' ',' | sed 's/,$//')
if [[ -n "${CF_IPV6_RANGES}" ]]; then
    ALLOWED_IPS="${ALLOWED_IPS},$(echo "${CF_IPV6_RANGES}" | tr '\n' ',' | sed 's/,$//')"
fi

# Generate client configuration
echo "Generating client configuration..."
sudo tee "${CONFIG_FILE}" > /dev/null <<EOF
# WireGuard Client Configuration for Cloudflare Bypass
# Generated: $(date)

[Interface]
PrivateKey = ${CLIENT_PRIVATE_KEY}
Address = 10.200.0.2/32
# DNS not modified - using system default

[Peer]
PublicKey = ${SERVER_PUBLIC_KEY}
Endpoint = ${SERVER_ENDPOINT}
# Only route Cloudflare IP ranges through VPN (split-tunnel)
AllowedIPs = ${ALLOWED_IPS}
PersistentKeepalive = 25
EOF

sudo chmod 600 "${CONFIG_FILE}"
echo -e "${GREEN}✓ Client configuration created: ${CONFIG_FILE}${NC}"

# Auto-register peer on server
SERVER_IP=$(echo "${SERVER_ENDPOINT}" | cut -d: -f1)

echo
echo "Registering client peer on server..."

# Check SSH connectivity first
if ! ssh -o BatchMode=yes -o ConnectTimeout=5 root@${SERVER_IP} "true" 2>/dev/null; then
    echo -e "${YELLOW}Warning: Cannot connect to server via SSH${NC}"
    echo -e "${YELLOW}You may need to manually add the peer to the server${NC}"
    echo
    echo "Client Public Key: ${CLIENT_PUBLIC_KEY}"
    echo "SSH command: ssh root@${SERVER_IP}"
    echo "Then add to /etc/wireguard/wg0.conf:"
    echo "[Peer]"
    echo "PublicKey = ${CLIENT_PUBLIC_KEY}"
    echo "AllowedIPs = 10.200.0.2/32"
    echo "PersistentKeepalive = 25"
    echo
else
    # Check if peer already exists
    EXISTING_PEER=$(ssh -o BatchMode=yes root@${SERVER_IP} "wg show wg0 peers 2>/dev/null" | grep -F "${CLIENT_PUBLIC_KEY}" || true)

    if [[ -n "${EXISTING_PEER}" ]]; then
        echo -e "${YELLOW}✓ Peer already registered on server${NC}"
    else
        # Add peer immediately (no restart needed)
        if ssh root@${SERVER_IP} "wg set wg0 peer ${CLIENT_PUBLIC_KEY} allowed-ips 10.200.0.2/32 persistent-keepalive 25" 2>/dev/null; then
            # Also append to config for persistence across reboots
            ssh root@${SERVER_IP} "cat >> /etc/wireguard/wg0.conf <<EOF

[Peer]
PublicKey = ${CLIENT_PUBLIC_KEY}
AllowedIPs = 10.200.0.2/32
PersistentKeepalive = 25
EOF"
            echo -e "${GREEN}✓ Peer registered on server${NC}"
        else
            echo -e "${YELLOW}Warning: Failed to register peer on server${NC}"
            echo -e "${YELLOW}You may need to manually add the peer${NC}"
            echo
            echo "Client Public Key: ${CLIENT_PUBLIC_KEY}"
        fi
    fi
fi

echo
echo -e "${GREEN}Configuration complete!${NC}"
echo
echo "Start the VPN with:"
echo -e "${GREEN}sudo ./cf-vpn start${NC}"
echo
echo "Or test the connection:"
echo -e "${GREEN}./cf-vpn test${NC}"
echo
