# Split-Tunnel WireGuard VPN for Cloudflare Ranges

A complete infrastructure-as-code solution to bypass Deutsche Telekom → Telia → Cloudflare peering congestion using a WireGuard VPN with split-tunneling.

## Problem

Deutsche Telekom's peering with Cloudflare through Telia is severely congested, causing:
- 1200ms+ latency to Cloudflare-hosted sites
- 40% packet loss
- Timeouts and failed connections

This setup routes only Cloudflare IP ranges through a Hetzner VPS, leaving all other traffic through your normal ISP connection.

## Solution Architecture

```
Your Device
    ├─> Cloudflare IPs ──────> [WireGuard VPN] ──> Hetzner ──> Cloudflare (fast!)
    └─> Everything else ─────> Deutsche Telekom (normal routing)
```

**Key Features:**
- Split-tunnel: Only Cloudflare traffic goes through VPN
- Infrastructure as Code: Reproducible with Terraform
- Configuration Management: Automated with Ansible
- Easy management: Simple CLI tool (`cf-vpn`)
- Low cost: ~€4-5/month for Hetzner CX11

## Prerequisites

- Hetzner Cloud account ([sign up here](https://www.hetzner.com/cloud))
- Terraform installed ✓
- Ansible installed ✓
- WireGuard tools installed ✓
- SSH key for server access (`~/.ssh/id_rsa.pub`)

## Quick Start

### 1. Configure Hetzner API Token

Get your API token from [Hetzner Cloud Console](https://console.hetzner.cloud/):

```bash
cd ~/projects/cf-wireguard-bypass/terraform
cp terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars and add your API token
```

### 2. Provision Infrastructure

```bash
cd ~/projects/cf-wireguard-bypass/terraform
terraform init
terraform plan
terraform apply
```

This creates:
- Hetzner VPS (CX11 or CX22)
- Firewall rules (WireGuard + SSH)
- SSH key configuration

### 3. Configure Server with Ansible

```bash
cd ~/projects/cf-wireguard-bypass/ansible
ansible-playbook -i inventory.yml playbook.yml
```

This installs and configures:
- WireGuard server
- IP forwarding and NAT
- Firewall rules (UFW)
- Fetches Cloudflare IP ranges

### 4. Generate Client Configuration

```bash
cd ~/projects/cf-wireguard-bypass/scripts
./generate-client-config.sh
```

This will:
- Generate client keypair
- Fetch server details from Terraform
- Fetch Cloudflare IP ranges
- Create client config: `/usr/local/etc/wireguard/cf-bypass.conf`
- Display your client public key

**IMPORTANT:** Copy the client public key displayed at the end and add it to the server:

```bash
# SSH to your server (IP shown in output)
ssh root@YOUR_SERVER_IP

# Edit WireGuard config
nano /etc/wireguard/wg0.conf

# Replace "REPLACE_WITH_CLIENT_PUBLIC_KEY" with your actual client public key

# Restart WireGuard
systemctl restart wg-quick@wg0
```

### 5. Start the VPN

```bash
cd ~/projects/cf-wireguard-bypass/scripts
sudo ./cf-vpn start
```

### 6. Test the Connection

```bash
./cf-vpn test
```

This will verify:
- Cloudflare sites are fast and accessible
- Non-Cloudflare traffic still uses your ISP
- Routes are correctly configured

## Usage

### cf-vpn CLI Tool

```bash
# Start VPN
sudo ./cf-vpn start

# Check status
./cf-vpn status

# Run diagnostics
./cf-vpn test

# Stop VPN
sudo ./cf-vpn stop

# Restart VPN
sudo ./cf-vpn restart

# Show help
./cf-vpn help
```

### Optional: Install Globally

```bash
sudo ln -s ~/projects/cf-wireguard-bypass/scripts/cf-vpn /usr/local/bin/cf-vpn
# Now you can run 'cf-vpn' from anywhere
```

## Verification

### Before VPN

```bash
# Test Cloudflare site (will be slow/timeout)
curl -w "Time: %{time_total}s\n" https://agents.craft.do/

# Check routing
traceroute agents.craft.do
# Should show Telia bottleneck
```

### After VPN

```bash
# Start VPN
sudo cf-vpn start

# Test Cloudflare site (should be fast)
curl -w "Time: %{time_total}s\n" https://agents.craft.do/
# Expected: <2 seconds

# Verify split-tunnel works
curl https://ipinfo.io/ip
# Should still show your Deutsche Telekom IP

# Check Cloudflare routing
curl https://cloudflare.com/cdn-cgi/trace
# Should be fast and show different IP

# Run built-in test
cf-vpn test
```

## Project Structure

```
cf-wireguard-bypass/
├── terraform/              # Infrastructure provisioning
│   ├── main.tf            # Hetzner Cloud resources
│   ├── variables.tf       # Configuration variables
│   ├── outputs.tf         # Server IP and details
│   ├── terraform.tfvars.example
│   └── .gitignore
├── ansible/               # Server configuration
│   ├── inventory.yml      # Server inventory
│   ├── playbook.yml       # Main playbook
│   ├── ansible.cfg        # Ansible settings
│   └── roles/
│       └── wireguard/     # WireGuard role
│           ├── tasks/main.yml
│           ├── templates/wg0.conf.j2
│           └── handlers/main.yml
├── scripts/
│   ├── generate-client-config.sh  # Generate client config
│   └── cf-vpn            # VPN management tool
└── README.md             # This file
```

## How It Works

### Split-Tunneling

WireGuard routes traffic based on `AllowedIPs` in the configuration:
- **Cloudflare ranges in AllowedIPs** → Routed through VPN tunnel
- **Everything else** → Uses normal system routing (Deutsche Telekom)

No complex routing tables or iptables rules needed on the client!

### Why This Works

1. **Bypasses congested peering:** Traffic goes Telekom → Hetzner → Cloudflare
2. **Better routing:** Hetzner has good peering with Cloudflare
3. **Minimal overhead:** Split-tunnel means only CF traffic is encrypted/tunneled
4. **Low latency:** Hetzner servers in Germany are geographically close

## Troubleshooting

### VPN won't start

```bash
# Check if config exists
ls -la /usr/local/etc/wireguard/cf-bypass.conf

# Check WireGuard is installed
which wg wg-quick

# Check config syntax
sudo wg-quick up /usr/local/etc/wireguard/cf-bypass.conf
```

### Server connection fails

```bash
# Check server is running
cd terraform
terraform show | grep ipv4_address

# Test SSH connection
ssh root@SERVER_IP

# Check WireGuard on server
ssh root@SERVER_IP "systemctl status wg-quick@wg0"
```

### Cloudflare sites still slow

```bash
# Verify VPN is running
cf-vpn status

# Check routes
ip route get 1.1.1.1
# Should show route through cf-bypass interface

# Check WireGuard handshake
sudo wg show
# Should show recent handshake and data transfer
```

### Non-Cloudflare traffic going through VPN

This means split-tunnel isn't working. Check:

```bash
# Verify your public IP is still ISP IP
curl https://ipinfo.io/ip

# Check AllowedIPs in config
grep AllowedIPs /usr/local/etc/wireguard/cf-bypass.conf
# Should only show Cloudflare ranges, not 0.0.0.0/0
```

## Maintenance

### Update Cloudflare IP Ranges

Cloudflare occasionally updates their IP ranges. To update:

```bash
cd ~/projects/cf-wireguard-bypass/scripts
./generate-client-config.sh  # Regenerates config with latest IPs
sudo cf-vpn restart
```

### Update Server Configuration

```bash
cd ~/projects/cf-wireguard-bypass/ansible
ansible-playbook -i inventory.yml playbook.yml
```

### Server OS Updates

```bash
ssh root@SERVER_IP
apt update && apt upgrade -y
reboot  # If kernel updated
```

## Cost Breakdown

- **Hetzner CX11:** ~€4.15/month (2 vCPU, 4GB RAM, 40GB SSD)
- **Hetzner CX22:** ~€5.83/month (2 vCPU, 4GB RAM, 80GB SSD) - better performance
- **Traffic:** 20TB/month included (way more than needed)

**Total:** €4-6/month depending on server type

## Security Notes

- Private keys never leave local machine or server
- All traffic through VPN is encrypted (ChaCha20Poly1305)
- Firewall only allows SSH and WireGuard ports
- SSH key authentication (no password auth)
- Config files have restrictive permissions (600)
- Keep `terraform.tfvars` and client keys safe (gitignored)

## Teardown

To completely remove all infrastructure:

```bash
cd ~/projects/cf-wireguard-bypass/terraform
terraform destroy
```

This deletes the server and all associated resources. Your monthly billing stops immediately.

## Advanced Configuration

### Change Server Location

Edit `terraform/variables.tf` or `terraform.tfvars`:

```hcl
server_location = "hel1"  # Helsinki for better routing to Nordic countries
# Options: nbg1 (Nuremberg), fsn1 (Falkenstein), hel1 (Helsinki)
```

Then `terraform apply` to recreate the server.

### Use Different Server Type

For better performance:

```hcl
server_type = "cx32"  # More CPU/RAM
```

### Add IPv6 Support

The configuration already supports IPv6. Cloudflare IPv6 ranges are automatically included in the client config.

### Multiple Clients

To add more devices:

1. Generate new keypair on each device
2. Add each client's public key as a new `[Peer]` section in `/etc/wireguard/wg0.conf` on the server
3. Assign each client a unique IP in the `10.200.0.0/24` range

## Contributing

This is a personal project, but feel free to adapt it for your needs.

## License

MIT License - Use freely

## Credits

Built to solve real-world peering issues with Deutsche Telekom → Cloudflare connectivity.

---

**Made with ☕ and frustration with Deutsche Telekom's peering**
