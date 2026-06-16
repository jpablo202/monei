output "elastic_ip_api-monei" { value = aws_eip.nat_api-monei.public_ip }
output "elastic_ip_bo-monei" { value = aws_eip.nat_bo-monei.public_ip }
output "nat_gateway_api-monei_id" { value = aws_nat_gateway.api-monei.id }
output "nat_gateway_bo-monei_id" { value = aws_nat_gateway.bo-monei.id }
