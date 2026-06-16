output "vpc_id" {
  description = "ID de la VPC"
  value       = module.vpc.vpc_id
}

output "elastic_ip_a" {
  description = "Elastic IP del NAT Gateway A (whitelist en Mbanq API)"
  value       = module.gateways.elastic_ip_api-monei
}

output "elastic_ip_b" {
  description = "Elastic IP del NAT Gateway B (whitelist en Mbanq Backoffice)"
  value       = module.gateways.elastic_ip_bo-monei
}

output "cloudfront_domain" {
  description = "Dominio de CloudFront para apuntar DNS"
  value       = module.cloudfront.cloudfront_domain_name
}

output "alb_dns_name" {
  description = "DNS interno del ALB (no exponer públicamente)"
  value       = module.ecs.alb_dns_name
  sensitive   = true
}

output "db_endpoint" {
  description = "Endpoint RDS (uso interno)"
  value       = module.rds.db_endpoint
  sensitive   = true
}

output "vpn_tunnel_a1_address" {
  description = "IP del túnel VPN 1 para Oficina A"
  value       = module.vpn.tunnel_a1_address
}

output "vpn_tunnel_b1_address" {
  description = "IP del túnel VPN 1 para Oficina B"
  value       = module.vpn.tunnel_b1_address
}

output "ecs_cluster_name" {
  description = "Nombre del cluster ECS"
  value       = module.ecs.cluster_name
}

output "monitoring_dashboard_url" {
  description = "URL directa al CloudWatch Dashboard"
  value       = module.monitoring.dashboard_url
}

output "monitoring_sns_topic_arn" {
  description = "ARN del SNS topic de alertas"
  value       = module.monitoring.sns_topic_arn
}
