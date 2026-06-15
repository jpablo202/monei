# ── Elastic IPs ───────────────────────────────────────────────────────────────
resource "aws_eip" "nat_a" {
  domain = "vpc"
  tags   = { Name = "${var.name_prefix}-eip-nat-a" }
}

resource "aws_eip" "nat_b" {
  domain = "vpc"
  tags   = { Name = "${var.name_prefix}-eip-nat-b" }
}

# ── NAT Gateways ──────────────────────────────────────────────────────────────
# NAT Gateway A → tráfico al API de Mbanq (Elastic IP a)
resource "aws_nat_gateway" "a" {
  allocation_id = aws_eip.nat_a.id
  subnet_id     = var.public_subnet_ids[0]
  tags          = { Name = "${var.name_prefix}-nat-a" }

  depends_on = [aws_eip.nat_a]
}

# NAT Gateway B → tráfico al Backoffice de Mbanq (Elastic IP b)
resource "aws_nat_gateway" "b" {
  allocation_id = aws_eip.nat_b.id
  subnet_id     = var.public_subnet_ids[1]
  tags          = { Name = "${var.name_prefix}-nat-b" }

  depends_on = [aws_eip.nat_b]
}

# ── Rutas en subredes de aplicación ───────────────────────────────────────────
# Tráfico general de internet desde ECS → NAT Gateway A (default)
resource "aws_route" "app_default_nat_a" {
  count                  = length(var.private_app_route_table_ids)
  route_table_id         = var.private_app_route_table_ids[count.index]
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id         = aws_nat_gateway.a.id
}

# Tráfico específico al Backoffice de Mbanq → NAT Gateway B (Elastic IP b)
# Esto permite que las oficinas (vía TGW) y el ECS usen IPs distintas
resource "aws_route" "app_mbanq_backoffice_nat_b" {
  count                  = length(var.private_app_route_table_ids)
  route_table_id         = var.private_app_route_table_ids[count.index]
  destination_cidr_block = var.mbanq_backoffice_cidr
  nat_gateway_id         = aws_nat_gateway.b.id
}

# ── Rutas en subredes TGW ─────────────────────────────────────────────────────
# Tráfico desde oficinas al Backoffice de Mbanq → NAT Gateway B
resource "aws_route" "tgw_mbanq_backoffice_nat_b" {
  count                  = length(var.private_tgw_route_table_ids)
  route_table_id         = var.private_tgw_route_table_ids[count.index]
  destination_cidr_block = var.mbanq_backoffice_cidr
  nat_gateway_id         = aws_nat_gateway.b.id
}

# Tráfico desde oficinas al API de Mbanq → NAT Gateway A
resource "aws_route" "tgw_mbanq_api_nat_a" {
  count                  = length(var.private_tgw_route_table_ids)
  route_table_id         = var.private_tgw_route_table_ids[count.index]
  destination_cidr_block = var.mbanq_api_cidr
  nat_gateway_id         = aws_nat_gateway.a.id
}
