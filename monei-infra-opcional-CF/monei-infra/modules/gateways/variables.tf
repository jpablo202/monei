variable "name_prefix" { type = string }
variable "vpc_id" { type = string }
variable "public_subnet_ids" { type = list(string) }
variable "private_app_route_table_ids" { type = list(string) }
variable "private_tgw_route_table_ids" { type = list(string) }
variable "mbanq_api_cidr" { type = string }
variable "mbanq_backoffice_cidr" { type = string }
