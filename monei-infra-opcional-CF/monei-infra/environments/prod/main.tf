terraform {
  required_version = ">= 1.6"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }

  # Descomenta y configura tu backend remoto
  # backend "s3" {
  #   bucket         = "monei-terraform-state"
  #   key            = "prod/terraform.tfstate"
  #   region         = "us-east-1"
  #   encrypt        = true
  #   dynamodb_table = "monei-terraform-locks"
  # }
}

provider "aws" {
  region = var.aws_region
  default_tags {
    tags = {
      Project     = var.project
      Environment = var.env
      ManagedBy   = "terraform"
    }
  }
}

# CloudFront requiere certificados en us-east-1
provider "aws" {
  alias  = "us_east_1"
  region = "us-east-1"
  default_tags {
    tags = {
      Project     = var.project
      Environment = var.env
      ManagedBy   = "terraform"
    }
  }
}

locals {
  name_prefix = "${var.project}-${var.env}"

  # Cuando CloudFront está deshabilitado, el ALB acepta tráfico directo desde internet.
  # Cuando está habilitado, solo acepta el prefix list de CloudFront (más seguro).
  enable_cloudfront = var.enable_cloudfront
}

# ── VPC ──────────────────────────────────────────────────────────────────────
module "vpc" {
  source = "../../modules/vpc"

  name_prefix              = local.name_prefix
  vpc_cidr                 = var.vpc_cidr
  availability_zones       = var.availability_zones
  public_subnet_cidrs      = var.public_subnet_cidrs
  private_app_subnet_cidrs = var.private_app_subnet_cidrs
  private_db_subnet_cidrs  = var.private_db_subnet_cidrs
  private_tgw_subnet_cidrs = var.private_tgw_subnet_cidrs
}

# ── NAT Gateways + Elastic IPs (Gateway A y B) ───────────────────────────────
module "gateways" {
  source = "../../modules/gateways"

  name_prefix       = local.name_prefix
  public_subnet_ids = module.vpc.public_subnet_ids
  vpc_id            = module.vpc.vpc_id

  private_app_route_table_ids = module.vpc.private_app_route_table_ids
  private_tgw_route_table_ids = module.vpc.private_tgw_route_table_ids

  mbanq_api_cidr        = var.mbanq_api_cidr
  mbanq_backoffice_cidr = var.mbanq_backoffice_cidr
}

# ── Transit Gateway + VPN Oficinas A y B ─────────────────────────────────────
module "vpn" {
  source = "../../modules/vpn"

  name_prefix         = local.name_prefix
  vpc_id              = module.vpc.vpc_id
  tgw_subnet_ids      = module.vpc.private_tgw_subnet_ids
  tgw_route_table_id  = module.vpc.private_tgw_route_table_ids[0]
  app_route_table_ids = module.vpc.private_app_route_table_ids
  vpc_cidr            = var.vpc_cidr

  office_a_ip   = var.office_a_ip
  office_a_cidr = var.office_a_cidr
  office_b_ip   = var.office_b_ip
  office_b_cidr = var.office_b_cidr
}

# ── RDS (Monei DB) ────────────────────────────────────────────────────────────
module "rds" {
  source = "../../modules/rds"

  name_prefix          = local.name_prefix
  vpc_id               = module.vpc.vpc_id
  db_subnet_ids        = module.vpc.private_db_subnet_ids
  allowed_sg_ids       = [module.ecs.ecs_sg_id]

  db_name              = var.db_name
  db_username          = var.db_username
  db_instance_class    = var.db_instance_class
  db_engine_version    = var.db_engine_version
  db_allocated_storage = var.db_allocated_storage
}

# ── ECS Fargate (API Server) ──────────────────────────────────────────────────
module "ecs" {
  source = "../../modules/ecs"

  name_prefix       = local.name_prefix
  vpc_id            = module.vpc.vpc_id
  app_subnet_ids    = module.vpc.private_app_subnet_ids

  api_image         = var.api_image
  api_cpu           = var.api_cpu
  api_memory        = var.api_memory
  api_desired_count = var.api_desired_count
  api_port          = var.api_port

  db_host       = module.rds.db_endpoint
  db_name       = var.db_name
  db_secret_arn = module.rds.db_secret_arn

  # Sin CloudFront: el ALB acepta tráfico abierto desde internet (staging).
  # Con CloudFront: solo acepta el prefix list de CF (producción).
  enable_cloudfront = local.enable_cloudfront

  nat_gateway_a_id = module.gateways.nat_gateway_a_id
}

# ── Monitoreo (CloudWatch Dashboard + Alarmas + SNS) ─────────────────────────
module "monitoring" {
  source = "../../modules/monitoring"

  name_prefix  = local.name_prefix
  aws_region   = var.aws_region
  alert_emails = var.alert_emails

  ecs_cluster_name   = module.ecs.cluster_name
  ecs_service_name   = module.ecs.service_name
  ecs_log_group_name = "/ecs/${local.name_prefix}/api"

  alb_arn_suffix              = module.ecs.alb_arn_suffix
  alb_target_group_arn_suffix = module.ecs.alb_target_group_arn_suffix

  rds_instance_id               = "${local.name_prefix}-db"
  rds_log_group_name            = "/aws/rds/instance/${local.name_prefix}-db/postgresql"
  rds_max_connections_threshold = var.rds_max_connections_threshold
  rds_has_replica               = false

  nat_gateway_a_id = module.gateways.nat_gateway_a_id
  nat_gateway_b_id = module.gateways.nat_gateway_b_id
}

# ── CloudFront + WAF (Front Door) — OPCIONAL ─────────────────────────────────
# Activar con: enable_cloudfront = true en terraform.tfvars
# Requiere: certificate_arn y api_domain configurados
module "cloudfront" {
  count  = local.enable_cloudfront ? 1 : 0
  source = "../../modules/cloudfront"

  providers = {
    aws           = aws
    aws.us_east_1 = aws.us_east_1
  }

  name_prefix     = local.name_prefix
  vpc_id          = module.vpc.vpc_id
  alb_dns_name    = module.ecs.alb_dns_name
  api_domain      = var.api_domain
  certificate_arn = var.certificate_arn
}
