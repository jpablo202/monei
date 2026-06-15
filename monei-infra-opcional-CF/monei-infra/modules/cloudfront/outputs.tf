output "cloudfront_domain_name" { value = aws_cloudfront_distribution.api.domain_name }
output "cloudfront_distribution_id" { value = aws_cloudfront_distribution.api.id }
output "alb_sg_id" { value = "" } # placeholder; el SG del ALB está en el módulo ECS
output "waf_web_acl_arn" { value = aws_wafv2_web_acl.api.arn }
output "cf_origin_secret_ssm" { value = aws_ssm_parameter.cf_secret.name }
