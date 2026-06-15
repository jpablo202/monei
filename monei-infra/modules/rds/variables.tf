variable "name_prefix" { type = string }
variable "vpc_id" { type = string }
variable "db_subnet_ids" { type = list(string) }
variable "allowed_sg_ids" { type = list(string) }
variable "db_name" { type = string }
variable "db_username" { type = string }
variable "db_instance_class" { type = string }
variable "db_engine_version" { type = string }
variable "db_allocated_storage" { type = number }

terraform {
  required_providers {
    random = { source = "hashicorp/random", version = "~> 3.0" }
  }
}
