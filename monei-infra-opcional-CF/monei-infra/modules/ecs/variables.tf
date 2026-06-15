variable "name_prefix" { type = string }
variable "vpc_id" { type = string }
variable "app_subnet_ids" { type = list(string) }
variable "api_image" { type = string }
variable "api_cpu" { type = number }
variable "api_memory" { type = number }
variable "api_desired_count" { type = number }
variable "api_port" { type = number }
variable "db_host" { type = string }
variable "db_name" { type = string }
variable "db_secret_arn" { type = string }
variable "nat_gateway_a_id" { type = string }

variable "enable_cloudfront" {
  description = "Si true: ALB solo acepta tráfico del prefix list de CloudFront y habilita listener HTTPS. Si false: ALB acepta tráfico abierto por HTTP (staging sin certificado)."
  type        = bool
  default     = false
}

variable "alb_certificate_arn" {
  description = "ARN del certificado ACM para el listener HTTPS del ALB. Solo requerido si enable_cloudfront = true."
  type        = string
  default     = ""
}
