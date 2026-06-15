variable "name_prefix" { type = string }
variable "aws_region" { type = string }

variable "alert_emails" {
  description = "Lista de emails que recibirán alertas via SNS"
  type        = list(string)
  default     = []
}

# ECS
variable "ecs_cluster_name" { type = string }
variable "ecs_service_name" { type = string }
variable "ecs_log_group_name" {
  description = "Nombre del CloudWatch Log Group del API (ej: /ecs/monei-prod/api)"
  type        = string
}

# ALB
variable "alb_arn_suffix" {
  description = "ARN suffix del ALB (parte después de 'loadbalancer/', ej: app/monei-prod-alb/1234abcd)"
  type        = string
}
variable "alb_target_group_arn_suffix" {
  description = "ARN suffix del target group (ej: targetgroup/monei-prod-tg-api/abcd1234)"
  type        = string
}

# RDS
variable "rds_instance_id" {
  description = "Identifier de la instancia RDS (ej: monei-prod-db)"
  type        = string
}
variable "rds_log_group_name" {
  description = "CloudWatch Log Group de PostgreSQL (ej: /aws/rds/instance/monei-prod-db/postgresql)"
  type        = string
}
variable "rds_max_connections_threshold" {
  description = "Umbral de conexiones para alarma (depende del instance class, ~80% del máximo)"
  type        = number
  default     = 80 # db.t3.medium soporta ~96 conexiones por defecto
}
variable "rds_has_replica" {
  description = "Activar alarma de replica lag si existe read replica"
  type        = bool
  default     = false
}

# NAT Gateways
variable "nat_gateway_a_id" { type = string }
variable "nat_gateway_b_id" { type = string }
