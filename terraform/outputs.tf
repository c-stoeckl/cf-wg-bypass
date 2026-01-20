output "server_ip" {
  description = "Public IPv4 address of the WireGuard server"
  value       = hcloud_server.wireguard.ipv4_address
}

output "wireguard_endpoint" {
  description = "WireGuard endpoint (IP:Port)"
  value       = "${hcloud_server.wireguard.ipv4_address}:${var.wireguard_port}"
}

output "ssh_command" {
  description = "SSH command to connect to the server"
  value       = "ssh root@${hcloud_server.wireguard.ipv4_address}"
}
