#!/usr/bin/env bash
set -euo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TERRAFORM_DIR="${PROJECT_DIR}/terraform"

echo -e "${BLUE}WireGuard VPN Infrastructure Destruction Safety Check${NC}"
echo "========================================================"
echo

cd "${TERRAFORM_DIR}"

# Check if terraform is initialized
if [[ ! -d ".terraform" ]]; then
    echo -e "${RED}Error: Terraform not initialized${NC}"
    exit 1
fi

# Show what will be destroyed
echo -e "${YELLOW}Resources that will be DESTROYED:${NC}"
echo
terraform state list
echo

# Get detailed information
echo -e "${YELLOW}Detailed resource information:${NC}"
echo
terraform show | grep -E "(resource|name|id|labels)" | head -30
echo

# Verify these are only WireGuard resources
echo -e "${YELLOW}Safety verification:${NC}"
RESOURCE_COUNT=$(terraform state list | wc -l | tr -d ' ')
echo "Total resources managed by Terraform: ${RESOURCE_COUNT}"
echo

if [[ "${RESOURCE_COUNT}" -ne 3 ]]; then
    echo -e "${RED}WARNING: Expected 3 resources, found ${RESOURCE_COUNT}${NC}"
    echo "Please review the resources above carefully!"
    echo
fi

# List what we expect
echo "Expected resources:"
echo "  1. hcloud_server.wireguard (cf-wireguard-vpn)"
echo "  2. hcloud_firewall.wireguard (wireguard-firewall)"
echo "  3. hcloud_ssh_key.default (cf-wireguard-key)"
echo

# Show terraform plan for destruction
echo -e "${YELLOW}Running terraform destroy plan...${NC}"
echo
terraform plan -destroy
echo

# Final confirmation
echo -e "${RED}═══════════════════════════════════════════════════════${NC}"
echo -e "${RED}WARNING: This will permanently delete the VPN server!${NC}"
echo -e "${RED}═══════════════════════════════════════════════════════${NC}"
echo
echo "This will destroy:"
echo "  - VPN server (46.224.238.127)"
echo "  - Firewall rules"
echo "  - SSH key"
echo
echo "Monthly billing will stop immediately."
echo
echo -e "${YELLOW}To proceed with destruction, run:${NC}"
echo -e "${GREEN}  cd ${TERRAFORM_DIR}${NC}"
echo -e "${GREEN}  terraform destroy${NC}"
echo
