output "elastic_ip_a" { value = aws_eip.nat_a.public_ip }
output "elastic_ip_b" { value = aws_eip.nat_b.public_ip }
output "nat_gateway_a_id" { value = aws_nat_gateway.a.id }
output "nat_gateway_b_id" { value = aws_nat_gateway.b.id }
