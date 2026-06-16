# ── Elastic IPs ───────────────────────────────────────────────────────────────
resource "aws_eip" "nat_api-monei" {
  domain = "vpc"
  tags   = { Name = "${var.name_prefix}-eip-nat-api-monei" }
}

resource "aws_eip" "nat_bo-monei" {
  domain = "vpc"
  tags   = { Name = "${var.name_prefix}-eip-nat-bo-monei" }
}

# ── NAT Gateways ──────────────────────────────────────────────────────────────
# NAT Gateway A → tráfico al API de Mbanq (Elastic IP a)
resource "aws_nat_gateway" "api-monei" {
  allocation_id = aws_eip.nat_api-monei.id
  subnet_id     = var.public_subnet_ids[0]
  tags          = { Name = "${var.name_prefix}-nat-a" }

  depends_on = [aws_eip.nat_api-monei]
}

# NAT Gateway B → tráfico al Backoffice de Mbanq (Elastic IP b)
resource "aws_nat_gateway" "bo-monei" {
  allocation_id = aws_eip.nat_bo-monei.id
  subnet_id     = var.public_subnet_ids[1]
  tags          = { Name = "${var.name_prefix}-nat-b" }

  depends_on = [aws_eip.nat_bo-monei]
}

# ── Rutas en subredes de aplicación (ECS) ───────────────────────────────────────────
# Tráfico general de internet desde ECS → NAT Gateway API (default)
resource "aws_route" "app_default_nat_api-monei" {
  count                  = length(var.private_app_route_table_ids)
  route_table_id         = var.private_app_route_table_ids[count.index]
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id         = aws_nat_gateway.api-monei.id
}

# Trafico al Backoffice de Mbanq → NAT Gateway BO
# Solo se crea si el CIDR del backoffice es diferente al del API
# Si son iguales, el trafico ya sale por NAT A (ruta default)
resource "aws_route" "app_mbanq_backoffice_nat_bo-monei" {
  count = (var.mbanq_backoffice_cidr != var.mbanq_api_cidr &&
    var.mbanq_backoffice_cidr != "0.0.0.0/0") ? length(var.private_app_route_table_ids) : 0

  route_table_id         = var.private_app_route_table_ids[count.index]
  destination_cidr_block = var.mbanq_backoffice_cidr
  nat_gateway_id         = aws_nat_gateway.bo-monei.id
}

# ── Rutas en subredes TGW (oficinas) ─────────────────────────────────────────
# Trafico al Backoffice → NAT Gateway BO
resource "aws_route" "tgw_mbanq_backoffice_nat_bo-monei" {
  count = (var.mbanq_backoffice_cidr != "0.0.0.0/0") ? length(var.private_tgw_route_table_ids) : 0

  route_table_id         = var.private_tgw_route_table_ids[count.index]
  destination_cidr_block = var.mbanq_backoffice_cidr
  nat_gateway_id         = aws_nat_gateway.bo-monei.id
}

# Trafico al API de Mbanq → NAT Gateway API
# Solo se crea si el CIDR del API es diferente al del backoffice
# (evita RouteAlreadyExists cuando ambos CIDRs son iguales)
resource "aws_route" "tgw_mbanq_api_nat_api-monei" {
  count = (var.mbanq_api_cidr != var.mbanq_backoffice_cidr &&
    var.mbanq_api_cidr != "0.0.0.0/0") ? length(var.private_tgw_route_table_ids) : 0

  route_table_id         = var.private_tgw_route_table_ids[count.index]
  destination_cidr_block = var.mbanq_api_cidr
  nat_gateway_id         = aws_nat_gateway.api-monei.id
}