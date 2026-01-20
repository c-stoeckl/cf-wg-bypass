output "server_id" {
  description = "Hetzner server ID"
  value       = hcloud_server.wireguard.id
}

output "server_name" {
  description = "Server name"
  value       = hcloud_server.wireguard.name
}

output "server_ip" {
  description = "Public IPv4 address of the WireGuard server"
  value       = hcloud_server.wireguard.ipv4_address
}

output "server_ipv6" {
  description = "Public IPv6 address of the WireGuard server"
  value       = hcloud_server.wireguard.ipv6_address
}

output "server_location" {
  description = "Server location"
  value       = hcloud_server.wireguard.location
}

output "server_type" {
  description = "Server type"
  value       = hcloud_server.wireguard.server_type
}

output "wireguard_endpoint" {
  description = "WireGuard endpoint (IP:Port)"
  value       = "${hcloud_server.wireguard.ipv4_address}:${var.wireguard_port}"
}

output "ssh_command" {
  description = "SSH command to connect to the server"
  value       = "ssh root@${hcloud_server.wireguard.ipv4_address}"
}
