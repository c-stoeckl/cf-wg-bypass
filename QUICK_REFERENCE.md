# Quick Reference Guide

Fast reference for common operations. For detailed info, see [DEPLOYMENT_PLAN.md](DEPLOYMENT_PLAN.md).

---

## Daily Operations

### Start VPN

**GUI (Recommended):**
```
Open WireGuard app → Toggle "CloudflareBypass" ON
```

**CLI:**
```bash
cd ~/projects/cf-wireguard-bypass
sudo wg-quick up ./cf-bypass.conf
```

### Stop VPN

**GUI:**
```
Open WireGuard app → Toggle "CloudflareBypass" OFF
```

**CLI:**
```bash
sudo wg-quick down ./cf-bypass.conf
```

### Check Status

**GUI:**
```
Click on "CloudflareBypass" in WireGuard app
```

**CLI:**
```bash
sudo wg show
```

---

## Quick Diagnostics

### Is VPN Connected?
```bash
sudo wg show | grep handshake
# Recent handshake = connected
```

### Are Routes Correct?
```bash
# Cloudflare should go through VPN
route -n get 104.16.0.1 | grep interface
# Output: interface: utun8 ✅

# Other sites should NOT
route -n get 8.8.8.8 | grep interface
# Output: interface: en0 ✅
```

### Is Performance Good?
```bash
time curl -s -o /dev/null https://agents.craft.do/
# Should be <2 seconds ✅
```

### What's My IP?
```bash
# Your ISP IP (should be Telekom)
curl -s https://ipinfo.io/ip

# Cloudflare sees (might be different if going through VPN)
curl -s https://cloudflare.com/cdn-cgi/trace | grep ip
```

---

## Troubleshooting

### VPN Won't Connect
```bash
# Check server is up
ping 46.224.238.127

# Check server WireGuard is running
ssh root@46.224.238.127 "systemctl status wg-quick@wg0"

# Restart client connection
sudo wg-quick down ./cf-bypass.conf
sudo wg-quick up ./cf-bypass.conf
```

### Slow Connection
```bash
# Check handshake is recent
sudo wg show | grep handshake
# Should be <2 minutes ago

# Force handshake
sudo wg-quick down ./cf-bypass.conf
sudo wg-quick up ./cf-bypass.conf
```

### Routes Not Working
```bash
# Verify config has AllowedIPs
grep AllowedIPs cf-bypass.conf

# Check routing table
netstat -rn | grep utun8

# Restart VPN
sudo wg-quick down ./cf-bypass.conf
sudo wg-quick up ./cf-bypass.conf
```

---

## Server Management

### SSH to Server
```bash
cd ~/projects/cf-wireguard-bypass/terraform
ssh root@$(terraform output -raw server_ip)
```

### Check Server Status
```bash
ssh root@$(terraform output -raw server_ip) "
  systemctl status wg-quick@wg0
  wg show
  uptime
"
```

### View Server Logs
```bash
ssh root@$(terraform output -raw server_ip) "journalctl -u wg-quick@wg0 -n 50"
```

### Restart Server WireGuard
```bash
ssh root@$(terraform output -raw server_ip) "systemctl restart wg-quick@wg0"
```

---

## Maintenance

### Update Cloudflare IP Ranges (Monthly)
```bash
cd ~/projects/cf-wireguard-bypass

# Fetch latest ranges
curl -s https://www.cloudflare.com/ips-v4 > .cf_ips_v4.txt
curl -s https://www.cloudflare.com/ips-v6 > .cf_ips_v6.txt

# Regenerate config (see DEPLOYMENT_PLAN.md Step 5)
# Then restart VPN
```

### Update Server OS (Monthly)
```bash
SERVER_IP=$(cd terraform && terraform output -raw server_ip)
ssh root@${SERVER_IP} "apt update && apt upgrade -y"
# Reboot if kernel updated
```

### Check Costs
```
Visit: https://console.hetzner.cloud/
Navigate to: Project → Billing
Expected: ~€4/month
```

---

## Infrastructure

### View Infrastructure
```bash
cd ~/projects/cf-wireguard-bypass/terraform
terraform show
```

### List Resources
```bash
cd ~/projects/cf-wireguard-bypass/terraform
terraform state list
# Should show:
# - hcloud_firewall.wireguard
# - hcloud_server.wireguard
# - hcloud_ssh_key.default
```

### Get Server IP
```bash
cd ~/projects/cf-wireguard-bypass/terraform
terraform output server_ip
```

### Destroy Everything
```bash
# SAFETY CHECK FIRST!
cd ~/projects/cf-wireguard-bypass/scripts
./safe-destroy.sh

# If safe, destroy
cd ~/projects/cf-wireguard-bypass/terraform
terraform destroy
```

---

## Configuration Files

| File | Location | Purpose |
|------|----------|---------|
| Client config | `~/projects/cf-wireguard-bypass/cf-bypass.conf` | WireGuard client |
| GUI config | `~/projects/cf-wireguard-bypass/CloudflareBypass.conf` | For GUI import |
| Server config | `/etc/wireguard/wg0.conf` (on server) | WireGuard server |
| Terraform state | `~/projects/cf-wireguard-bypass/terraform/terraform.tfstate` | Infrastructure |
| Client keys | `~/projects/cf-wireguard-bypass/.client_*.key` | Authentication |

---

## Important IPs & Ports

| Item | Value |
|------|-------|
| Server IP | 46.224.238.127 |
| WireGuard Port | 51820/udp |
| Server VPN IP | 10.200.0.1 |
| Client VPN IP | 10.200.0.2 |
| VPN Network | 10.200.0.0/24 |

---

## Key Commands

```bash
# Status
sudo wg show

# Start
sudo wg-quick up ./cf-bypass.conf

# Stop
sudo wg-quick down ./cf-bypass.conf

# Test routing
route -n get 104.16.0.1

# Test performance
time curl -s -o /dev/null https://agents.craft.do/

# Check ISP IP
curl -s https://ipinfo.io/ip

# SSH to server
ssh root@46.224.238.127
```

---

## Performance Expectations

| Metric | Expected |
|--------|----------|
| Handshake interval | Every 25 seconds |
| Latency to CF | <100ms |
| Page load time | <2 seconds |
| Packet loss | 0% |
| Bandwidth overhead | ~5% (WireGuard encryption) |
| Non-CF impact | None |

---

## When to Restart VPN

Restart if:
- Handshake older than 3 minutes
- Cloudflare sites slow/timing out
- No transfer data showing
- After server maintenance
- After updating IP ranges

Don't restart if:
- Everything working fine
- Just occasional slow load
- Only non-CF sites affected

---

## Support Resources

- **Documentation:** See README.md, DEPLOYMENT_PLAN.md, LESSONS_LEARNED.md
- **WireGuard Docs:** https://www.wireguard.com/quickstart/
- **Hetzner Docs:** https://docs.hetzner.cloud/
- **Cloudflare Status:** https://www.cloudflarestatus.com/
- **Issue Tracker:** ~/projects/cf-wireguard-bypass/DEPLOYMENT_LOG.md

---

**Last Updated:** January 20, 2026
**Server Location:** Nuremberg, Germany (nbg1)
**Monthly Cost:** ~€4
