terraform {
  required_providers {
    aws = {
      source                = "hashicorp/aws"
      configuration_aliases = [aws.us_east_1]
    }
  }
}

# ── WAF Web ACL (us-east-1 obligatorio para CloudFront) ───────────────────────
resource "aws_wafv2_web_acl" "api" {
  provider    = aws.us_east_1
  name        = "${var.name_prefix}-waf-api"
  description = "WAF para el API de Monei"
  scope       = "CLOUDFRONT"

  default_action {
    allow {}
  }

  # Regla: AWS Managed – Core Rule Set
  rule {
    name     = "AWSManagedRulesCoreRuleSet"
    priority = 1

    override_action { none {} }

    statement {
      managed_rule_group_statement {
        name        = "AWSManagedRulesCoreRuleSet"
        vendor_name = "AWS"
      }
    }

    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "${var.name_prefix}-crs"
      sampled_requests_enabled   = true
    }
  }

  # Regla: rate limiting (500 req/5min por IP)
  rule {
    name     = "RateLimitPerIP"
    priority = 2

    action { block {} }

    statement {
      rate_based_statement {
        limit              = 500
        aggregate_key_type = "IP"
      }
    }

    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "${var.name_prefix}-rate-limit"
      sampled_requests_enabled   = true
    }
  }

  # Regla: bloquear IPs conocidas maliciosas
  rule {
    name     = "AWSManagedRulesAmazonIpReputationList"
    priority = 3

    override_action { none {} }

    statement {
      managed_rule_group_statement {
        name        = "AWSManagedRulesAmazonIpReputationList"
        vendor_name = "AWS"
      }
    }

    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "${var.name_prefix}-ip-reputation"
      sampled_requests_enabled   = true
    }
  }

  visibility_config {
    cloudwatch_metrics_enabled = true
    metric_name                = "${var.name_prefix}-waf"
    sampled_requests_enabled   = true
  }
}

# ── CloudFront Distribution ───────────────────────────────────────────────────
resource "aws_cloudfront_distribution" "api" {
  enabled         = true
  is_ipv6_enabled = true
  comment         = "${var.name_prefix} API Distribution"
  price_class     = "PriceClass_100" # US + Europe (más barato)
  aliases         = [var.api_domain]
  web_acl_id      = aws_wafv2_web_acl.api.arn

  origin {
    domain_name = var.alb_dns_name
    origin_id   = "${var.name_prefix}-alb-origin"

    custom_origin_config {
      http_port              = 80
      https_port             = 443
      origin_protocol_policy = "https-only"
      origin_ssl_protocols   = ["TLSv1.2"]
    }

    # Header secreto para que el ALB rechace tráfico que no venga de CloudFront
    custom_header {
      name  = "X-CloudFront-Secret"
      value = random_password.cf_secret.result
    }
  }

  # Cache behavior por defecto – API no cacheable
  default_cache_behavior {
    allowed_methods        = ["DELETE", "GET", "HEAD", "OPTIONS", "PATCH", "POST", "PUT"]
    cached_methods         = ["GET", "HEAD"]
    target_origin_id       = "${var.name_prefix}-alb-origin"
    viewer_protocol_policy = "redirect-to-https"
    compress               = true

    cache_policy_id          = data.aws_cloudfront_cache_policy.no_cache.id
    origin_request_policy_id = data.aws_cloudfront_origin_request_policy.all_viewer.id

    min_ttl     = 0
    default_ttl = 0
    max_ttl     = 0
  }

  restrictions {
    geo_restriction {
      restriction_type = "none"
    }
  }

  viewer_certificate {
    acm_certificate_arn      = var.certificate_arn
    ssl_support_method       = "sni-only"
    minimum_protocol_version = "TLSv1.2_2021"
  }

  logging_config {
    bucket          = aws_s3_bucket.cf_logs.bucket_domain_name
    include_cookies = false
    prefix          = "cf/"
  }
}

resource "random_password" "cf_secret" {
  length  = 32
  special = false
}

# Cache policies de AWS administradas
data "aws_cloudfront_cache_policy" "no_cache" {
  name = "CachingDisabled"
}

data "aws_cloudfront_origin_request_policy" "all_viewer" {
  name = "AllViewer"
}

# ── S3 para logs de CloudFront ────────────────────────────────────────────────
resource "aws_s3_bucket" "cf_logs" {
  bucket        = "${var.name_prefix}-cf-access-logs"
  force_destroy = false
}

resource "aws_s3_bucket_lifecycle_configuration" "cf_logs" {
  bucket = aws_s3_bucket.cf_logs.id
  rule {
    id     = "expire-old-logs"
    status = "Enabled"
    expiration { days = 90 }
    filter { prefix = "cf/" }
  }
}

# ── Guardar el secret en SSM para referencia ──────────────────────────────────
resource "aws_ssm_parameter" "cf_secret" {
  name  = "/${var.name_prefix}/cloudfront/origin-secret"
  type  = "SecureString"
  value = random_password.cf_secret.result
}
