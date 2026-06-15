variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "us-east-1"
}

variable "project" {
  description = "Project name prefix"
  type        = string
  default     = "monei"
}

variable "env" {
  description = "Environment name"
  type        = string
  default     = "prod"
}

# ── VPC ─────────────────────────────────────────────────────────────────────
variable "vpc_cidr" {
  description = "CIDR block para la VPC principal"
  type        = string
  default     = "10.0.0.0/16"
}

variable "public_subnet_cidrs" {
  description = "CIDRs para subredes públicas (NAT Gateways)"
  type        = list(string)
  default     = ["10.0.1.0/24", "10.0.2.0/24"]
}

variable "private_app_subnet_cidrs" {
  description = "CIDRs para subredes privadas (ECS)"
  type        = list(string)
  default     = ["10.0.10.0/24", "10.0.11.0/24"]
}

variable "private_db_subnet_cidrs" {
  description = "CIDRs para subredes privadas (RDS)"
  type        = list(string)
  default     = ["10.0.20.0/24", "10.0.21.0/24"]
}

variable "private_tgw_subnet_cidrs" {
  description = "CIDRs para subredes del Transit Gateway"
  type        = list(string)
  default     = ["10.0.30.0/24", "10.0.31.0/24"]
}

variable "availability_zones" {
  description = "AZs a utilizar"
  type        = list(string)
  default     = ["us-east-1a", "us-east-1b"]
}

# ── VPN / Oficinas ───────────────────────────────────────────────────────────
variable "office_a_ip" {
  description = "IP pública del router de Oficina A"
  type        = string
}

variable "office_a_cidr" {
  description = "CIDR local de Oficina A"
  type        = string
  default     = "192.168.1.0/24"
}

variable "office_b_ip" {
  description = "IP pública del router de Oficina B"
  type        = string
}

variable "office_b_cidr" {
  description = "CIDR local de Oficina B"
  type        = string
  default     = "192.168.2.0/24"
}

# ── Mbanq (proveedor externo) ─────────────────────────────────────────────────
variable "mbanq_api_cidr" {
  description = "CIDR de la API de Mbanq (para SG egress)"
  type        = string
  default     = "0.0.0.0/0" # reemplazar con IP real de Mbanq
}

variable "mbanq_backoffice_cidr" {
  description = "CIDR del Backoffice de Mbanq"
  type        = string
  default     = "0.0.0.0/0" # reemplazar con IP real de Mbanq
}

# ── ECS / API Server ─────────────────────────────────────────────────────────
variable "api_image" {
  description = "URI de la imagen Docker del API Server (ECR)"
  type        = string
}

variable "api_cpu" {
  description = "CPU units para la tarea ECS (1024 = 1 vCPU)"
  type        = number
  default     = 512
}

variable "api_memory" {
  description = "Memoria en MiB para la tarea ECS"
  type        = number
  default     = 1024
}

variable "api_desired_count" {
  description = "Número deseado de tareas ECS"
  type        = number
  default     = 2
}

variable "api_port" {
  description = "Puerto en el que escucha el API Server"
  type        = number
  default     = 3000
}

# ── RDS ──────────────────────────────────────────────────────────────────────
variable "db_instance_class" {
  description = "Tipo de instancia RDS"
  type        = string
  default     = "db.t3.medium"
}

variable "db_name" {
  description = "Nombre de la base de datos"
  type        = string
  default     = "moneidb"
}

variable "db_username" {
  description = "Usuario master de RDS"
  type        = string
  default     = "moneiapp"
  sensitive   = true
}

variable "db_engine_version" {
  description = "Versión del engine PostgreSQL"
  type        = string
  default     = "15.4"
}

variable "db_allocated_storage" {
  description = "Almacenamiento inicial en GB"
  type        = number
  default     = 20
}

# ── CloudFront / WAF ─────────────────────────────────────────────────────────
variable "enable_cloudfront" {
  description = "Habilitar CloudFront + WAF. Requiere certificate_arn y api_domain. Desactivar para deploy sin certificado ACM."
  type        = bool
  default     = false
}

variable "api_domain" {
  description = "Dominio público del API (ej: api.monei.com). Solo requerido si enable_cloudfront = true."
  type        = string
  default     = ""
}

variable "certificate_arn" {
  description = "ARN del certificado ACM (us-east-1). Solo requerido si enable_cloudfront = true."
  type        = string
  default     = ""
}

# ── Monitoreo ─────────────────────────────────────────────────────────────────
variable "alert_emails" {
  description = "Emails que recibirán alertas (SNS). Confirmar suscripción tras el apply."
  type        = list(string)
  default     = []
}

variable "rds_max_connections_threshold" {
  description = "Umbral de conexiones RDS para alarma (~80% del máximo del instance class)"
  type        = number
  default     = 80
}
