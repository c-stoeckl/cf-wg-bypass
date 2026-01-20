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

# Display client public key for server configuration
echo
echo -e "${YELLOW}================================================${NC}"
echo -e "${YELLOW}IMPORTANT: Add this to your server configuration${NC}"
echo -e "${YELLOW}================================================${NC}"
echo
echo "Client Public Key:"
echo -e "${GREEN}${CLIENT_PUBLIC_KEY}${NC}"
echo
echo "SSH to your server and run:"
echo -e "${GREEN}ssh root@$(echo ${SERVER_ENDPOINT} | cut -d: -f1)${NC}"
echo
echo "Then edit /etc/wireguard/wg0.conf and replace:"
echo "  REPLACE_WITH_CLIENT_PUBLIC_KEY"
echo "with:"
echo "  ${CLIENT_PUBLIC_KEY}"
echo
echo "Finally, restart WireGuard on the server:"
echo -e "${GREEN}systemctl restart wg-quick@wg0${NC}"
echo
echo -e "${YELLOW}================================================${NC}"
echo
echo "Once done, start the VPN with:"
echo -e "${GREEN}./cf-vpn start${NC}"
echo
