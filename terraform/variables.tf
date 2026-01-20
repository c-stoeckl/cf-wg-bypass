variable "hcloud_token" {
  description = "Hetzner Cloud API token"
  type        = string
  sensitive   = true
}

variable "server_name" {
  description = "Name of the WireGuard server"
  type        = string
  default     = "cf-wireguard-vpn"
}

variable "server_type" {
  description = "Hetzner server type (CAX11 is cheapest ARM-based)"
  type        = string
  default     = "cax11"  # cax11 ARM-based, good performance and cheap
}

variable "server_location" {
  description = "Server location (nbg1=Nuremberg, fsn1=Falkenstein, hel1=Helsinki)"
  type        = string
  default     = "nbg1"  # Nuremberg, Germany
}

variable "ssh_public_key_path" {
  description = "Path to SSH public key for server access"
  type        = string
  default     = "~/.ssh/id_rsa.pub"
}

variable "wireguard_port" {
  description = "WireGuard UDP port"
  type        = string
  default     = "51820"
}
