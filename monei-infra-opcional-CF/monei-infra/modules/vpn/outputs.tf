output "transit_gateway_id" { value = aws_ec2_transit_gateway.main.id }
output "tunnel_a1_address" { value = aws_vpn_connection.office_a.tunnel1_address }
output "tunnel_a2_address" { value = aws_vpn_connection.office_a.tunnel2_address }
output "tunnel_b1_address" { value = aws_vpn_connection.office_b.tunnel1_address }
output "tunnel_b2_address" { value = aws_vpn_connection.office_b.tunnel2_address }
output "vpn_office_a_id" { value = aws_vpn_connection.office_a.id }
output "vpn_office_b_id" { value = aws_vpn_connection.office_b.id }
