# Site-to-site VPN to Blue Nile Mashreg Bank. Static routing: the form gave a
# gateway address and remote subnets, and no BGP ASN. AWS still requires an
# ASN on the customer gateway; 65000 is not used to exchange routes.
#
# AWS accepts one customer-side selector. 0.0.0.0/0 covers both bank networks.
# The VPC only routes the prefixes in bnmb_network_cidrs into the tunnel.
#
# Both tunnels share one pre-shared key. Phase 1 lifetime is 28800 seconds and
# phase 2 is 3600 seconds with DH group 14, which is as close as AWS Site-to-Site
# VPN can get to the bank form (86400, 43200, and PFS disabled).

variable "bnmb_gateway_ip" {
  type = string
}

variable "bnmb_network_cidrs" {
  type        = list(string)
  description = "BNMB networks routed through the VPN."
}

resource "random_password" "bnmb_vpn" {
  length  = 32
  special = false
}

resource "aws_customer_gateway" "bnmb" {
  bgp_asn    = 65000
  ip_address = var.bnmb_gateway_ip
  type       = "ipsec.1"

  tags = {
    Name = "${local.name_prefix}-bnmb"
  }
}

resource "aws_vpn_gateway" "bnmb" {
  vpc_id = module.networking.vpc_id

  tags = {
    Name = "${local.name_prefix}-bnmb"
  }
}

resource "aws_vpn_connection" "bnmb" {
  vpn_gateway_id           = aws_vpn_gateway.bnmb.id
  customer_gateway_id      = aws_customer_gateway.bnmb.id
  type                     = "ipsec.1"
  static_routes_only       = true
  local_ipv4_network_cidr  = "0.0.0.0/0"
  remote_ipv4_network_cidr = var.vpc_cidr

  tunnel1_preshared_key = "k${random_password.bnmb_vpn.result}"
  tunnel2_preshared_key = "k${random_password.bnmb_vpn.result}"

  tunnel1_ike_versions = ["ikev2"]
  tunnel2_ike_versions = ["ikev2"]

  tunnel1_phase1_encryption_algorithms = ["AES256"]
  tunnel2_phase1_encryption_algorithms = ["AES256"]
  tunnel1_phase2_encryption_algorithms = ["AES256"]
  tunnel2_phase2_encryption_algorithms = ["AES256"]

  tunnel1_phase1_integrity_algorithms = ["SHA2-256"]
  tunnel2_phase1_integrity_algorithms = ["SHA2-256"]
  tunnel1_phase2_integrity_algorithms = ["SHA2-256"]
  tunnel2_phase2_integrity_algorithms = ["SHA2-256"]

  tunnel1_phase1_dh_group_numbers = [14]
  tunnel2_phase1_dh_group_numbers = [14]
  tunnel1_phase2_dh_group_numbers = [14]
  tunnel2_phase2_dh_group_numbers = [14]

  tunnel1_phase1_lifetime_seconds = 28800
  tunnel2_phase1_lifetime_seconds = 28800
  tunnel1_phase2_lifetime_seconds = 3600
  tunnel2_phase2_lifetime_seconds = 3600

  tunnel1_log_options {
    cloudwatch_log_options {
      log_enabled       = true
      log_group_arn     = aws_cloudwatch_log_group.bnmb_vpn.arn
      log_output_format = "json"
    }
  }

  tunnel2_log_options {
    cloudwatch_log_options {
      log_enabled       = true
      log_group_arn     = aws_cloudwatch_log_group.bnmb_vpn.arn
      log_output_format = "json"
    }
  }

  tags = {
    Name = "${local.name_prefix}-bnmb"
  }
}

resource "aws_cloudwatch_log_group" "bnmb_vpn" {
  name              = "/wasta-prod/bnmb-vpn"
  retention_in_days = 30
}

resource "aws_vpn_connection_route" "bnmb" {
  for_each               = toset(var.bnmb_network_cidrs)
  vpn_connection_id      = aws_vpn_connection.bnmb.id
  destination_cidr_block = each.value
}

moved {
  from = aws_vpn_connection_route.bnmb
  to   = aws_vpn_connection_route.bnmb["192.168.14.0/24"]
}

resource "aws_vpn_gateway_route_propagation" "bnmb" {
  vpn_gateway_id = aws_vpn_gateway.bnmb.id
  route_table_id = module.networking.private_route_table_id
}

output "bnmb_vpn_tunnel1_address" {
  value = aws_vpn_connection.bnmb.tunnel1_address
}

output "bnmb_vpn_tunnel2_address" {
  value = aws_vpn_connection.bnmb.tunnel2_address
}

output "bnmb_vpn_preshared_key" {
  value     = "k${random_password.bnmb_vpn.result}"
  sensitive = true
}
