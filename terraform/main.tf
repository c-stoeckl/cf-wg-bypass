terraform {
  required_providers {
    hcloud = {
      source  = "hetznercloud/hcloud"
      version = "~> 1.45"
    }
  }
  required_version = ">= 1.0"
}

provider "hcloud" {
  token = var.hcloud_token
}

# SSH key for server access
resource "hcloud_ssh_key" "default" {
  name       = "cf-wireguard-key"
  public_key = file(var.ssh_public_key_path)

  labels = {
    purpose = "wireguard-vpn"
    managed = "terraform"
  }
}

# Firewall for WireGuard server
resource "hcloud_firewall" "wireguard" {
  name = "wireguard-firewall"

  labels = {
    purpose = "wireguard-vpn"
    managed = "terraform"
  }

  # Allow SSH
  rule {
    direction = "in"
    protocol  = "tcp"
    port      = "22"
    source_ips = [
      "0.0.0.0/0",
      "::/0"
    ]
  }

  # Allow WireGuard
  rule {
    direction = "in"
    protocol  = "udp"
    port      = var.wireguard_port
    source_ips = [
      "0.0.0.0/0",
      "::/0"
    ]
  }

  # Allow ICMP (ping)
  rule {
    direction = "in"
    protocol  = "icmp"
    source_ips = [
      "0.0.0.0/0",
      "::/0"
    ]
  }
}

# VPS server
resource "hcloud_server" "wireguard" {
  name        = var.server_name
  server_type = var.server_type
  location    = var.server_location
  image       = "ubuntu-22.04"

  ssh_keys = [hcloud_ssh_key.default.id]

  firewall_ids = [hcloud_firewall.wireguard.id]

  labels = {
    purpose = "wireguard-vpn"
    managed = "terraform"
  }

  # Enable backups if desired (adds 20% to cost)
  # backups = true

  public_net {
    ipv4_enabled = true
    ipv6_enabled = true
  }

  # Wait for server to be fully ready
  lifecycle {
    create_before_destroy = true
  }
}
