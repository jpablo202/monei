# ── Transit Gateway ───────────────────────────────────────────────────────────
resource "aws_ec2_transit_gateway" "main" {
  description                     = "${var.name_prefix} TGW hub para oficinas"
  default_route_table_association = "enable"
  default_route_table_propagation = "enable"
  vpn_ecmp_support                = "enable"
  dns_support                     = "enable"

  tags = { Name = "${var.name_prefix}-tgw" }
}

# ── Attachment TGW a la VPC ───────────────────────────────────────────────────
resource "aws_ec2_transit_gateway_vpc_attachment" "main" {
  transit_gateway_id = aws_ec2_transit_gateway.main.id
  vpc_id             = var.vpc_id
  subnet_ids         = var.tgw_subnet_ids

  dns_support                                     = "enable"
  transit_gateway_default_route_table_association = true
  transit_gateway_default_route_table_propagation = true

  tags = { Name = "${var.name_prefix}-tgw-vpc-attachment" }
}

# ── Customer Gateways (routers de las oficinas) ───────────────────────────────
resource "aws_customer_gateway" "office_a" {
  bgp_asn    = 65000
  ip_address = var.office_a_ip
  type       = "ipsec.1"
  tags       = { Name = "${var.name_prefix}-cgw-office-a" }
}

resource "aws_customer_gateway" "office_b" {
  bgp_asn    = 65001
  ip_address = var.office_b_ip
  type       = "ipsec.1"
  tags       = { Name = "${var.name_prefix}-cgw-office-b" }
}

# ── VPN Connections (attachadas al TGW) ──────────────────────────────────────
resource "aws_vpn_connection" "office_a" {
  transit_gateway_id  = aws_ec2_transit_gateway.main.id
  customer_gateway_id = aws_customer_gateway.office_a.id
  type                = "ipsec.1"
  static_routes_only  = true

  tags = { Name = "${var.name_prefix}-vpn-office-a" }
}

resource "aws_vpn_connection" "office_b" {
  transit_gateway_id  = aws_ec2_transit_gateway.main.id
  customer_gateway_id = aws_customer_gateway.office_b.id
  type                = "ipsec.1"
  static_routes_only  = true

  tags = { Name = "${var.name_prefix}-vpn-office-b" }
}

# ── Rutas estáticas en el TGW (no en la VPN directamente) ────────────────────
# Cuando la VPN está attachada a un TGW, las rutas se agregan
# en la route table del TGW, no como aws_vpn_connection_route
resource "aws_ec2_transit_gateway_route" "office_a" {
  destination_cidr_block         = var.office_a_cidr
  transit_gateway_attachment_id  = aws_vpn_connection.office_a.transit_gateway_attachment_id
  transit_gateway_route_table_id = aws_ec2_transit_gateway.main.association_default_route_table_id

  depends_on = [aws_vpn_connection.office_a]
}

resource "aws_ec2_transit_gateway_route" "office_b" {
  destination_cidr_block         = var.office_b_cidr
  transit_gateway_attachment_id  = aws_vpn_connection.office_b.transit_gateway_attachment_id
  transit_gateway_route_table_id = aws_ec2_transit_gateway.main.association_default_route_table_id

  depends_on = [aws_vpn_connection.office_b]
}

# ── Rutas en subredes privadas → TGW para tráfico de regreso a oficinas ───────
resource "aws_route" "app_to_office_a" {
  count                  = length(var.app_route_table_ids)
  route_table_id         = var.app_route_table_ids[count.index]
  destination_cidr_block = var.office_a_cidr
  transit_gateway_id     = aws_ec2_transit_gateway.main.id

  depends_on = [aws_ec2_transit_gateway_vpc_attachment.main]
}

resource "aws_route" "app_to_office_b" {
  count                  = length(var.app_route_table_ids)
  route_table_id         = var.app_route_table_ids[count.index]
  destination_cidr_block = var.office_b_cidr
  transit_gateway_id     = aws_ec2_transit_gateway.main.id

  depends_on = [aws_ec2_transit_gateway_vpc_attachment.main]
}

# ── CloudWatch Alarms para el estado de los túneles VPN ──────────────────────
resource "aws_cloudwatch_metric_alarm" "vpn_a_tunnel_state" {
  alarm_name          = "${var.name_prefix}-vpn-office-a-tunnel-down"
  comparison_operator = "LessThanThreshold"
  evaluation_periods  = 2
  metric_name         = "TunnelState"
  namespace           = "AWS/VPN"
  period              = 60
  statistic           = "Maximum"
  threshold           = 1
  alarm_description   = "Túnel VPN Oficina A caído"

  dimensions = {
    VpnId = aws_vpn_connection.office_a.id
  }
}

resource "aws_cloudwatch_metric_alarm" "vpn_b_tunnel_state" {
  alarm_name          = "${var.name_prefix}-vpn-office-b-tunnel-down"
  comparison_operator = "LessThanThreshold"
  evaluation_periods  = 2
  metric_name         = "TunnelState"
  namespace           = "AWS/VPN"
  period              = 60
  statistic           = "Maximum"
  threshold           = 1
  alarm_description   = "Túnel VPN Oficina B caído"

  dimensions = {
    VpnId = aws_vpn_connection.office_b.id
  }
}
