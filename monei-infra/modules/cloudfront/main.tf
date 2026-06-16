terraform {
  required_providers {
    aws = {
      source                = "hashicorp/aws"
      configuration_aliases = [aws.us_east_1]
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.0"
    }
    time = {
      source  = "hashicorp/time"
      version = "~> 0.9"
    }
  }
}

resource "aws_wafv2_web_acl" "api" {
  provider    = aws.us_east_1
  name        = "${var.name_prefix}-waf-api"
  description = "WAF for Monei API"
  scope       = "CLOUDFRONT"

  default_action {
    allow {}
  }

  rule {
    name     = "RateLimitPerIP"
    priority = 1

    action {
      block {}
    }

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

  rule {
    name     = "BlockUncommonMethods"
    priority = 2

    action {
      block {}
    }

    statement {
      not_statement {
        statement {
          byte_match_statement {
            field_to_match {
              method {}
            }
            positional_constraint = "EXACTLY"
            search_string         = "GET"
            text_transformation {
              priority = 0
              type     = "NONE"
            }
          }
        }
      }
    }

    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "${var.name_prefix}-block-methods"
      sampled_requests_enabled   = true
    }
  }

  visibility_config {
    cloudwatch_metrics_enabled = true
    metric_name                = "${var.name_prefix}-waf"
    sampled_requests_enabled   = true
  }
}

resource "aws_cloudfront_distribution" "api" {
  provider        = aws.us_east_1
  enabled         = true
  is_ipv6_enabled = true
  comment         = "${var.name_prefix} API Distribution"
  price_class     = "PriceClass_100"
  aliases         = [var.api_domain]
  web_acl_id      = aws_wafv2_web_acl.api.arn
  depends_on      = [aws_s3_bucket_acl.cf_logs]

  origin {
    domain_name = var.alb_dns_name
    origin_id   = "${var.name_prefix}-alb-origin"

    custom_origin_config {
      http_port              = 80
      https_port             = 443
      origin_protocol_policy = "https-only"
      origin_ssl_protocols   = ["TLSv1.2"]
    }

    custom_header {
      name  = "X-CloudFront-Secret"
      value = random_password.cf_secret.result
    }
  }

  default_cache_behavior {
    allowed_methods        = ["DELETE", "GET", "HEAD", "OPTIONS", "PATCH", "POST", "PUT"]
    cached_methods         = ["GET", "HEAD"]
    target_origin_id       = "${var.name_prefix}-alb-origin"
    viewer_protocol_policy = "redirect-to-https"
    compress               = true

    cache_policy_id          = "4135ea2d-6df8-44a3-9df3-4b5a84be39ad"
    origin_request_policy_id = "216adef6-5c7f-47e4-b989-5492eafa07d3"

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

resource "aws_s3_bucket" "cf_logs" {
  provider      = aws.us_east_1
  bucket        = "${var.name_prefix}-cf-access-logs"
  force_destroy = false
}

resource "time_sleep" "wait_for_cf_bucket" {
  depends_on      = [aws_s3_bucket.cf_logs]
  create_duration = "30s"
}

resource "aws_s3_bucket_ownership_controls" "cf_logs" {
  provider   = aws.us_east_1
  bucket     = aws_s3_bucket.cf_logs.id
  depends_on = [time_sleep.wait_for_cf_bucket]

  rule {
    object_ownership = "BucketOwnerPreferred"
  }
}

resource "aws_s3_bucket_acl" "cf_logs" {
  provider   = aws.us_east_1
  bucket     = aws_s3_bucket.cf_logs.id
  acl        = "private"
  depends_on = [aws_s3_bucket_ownership_controls.cf_logs]
}

resource "aws_s3_bucket_lifecycle_configuration" "cf_logs" {
  provider = aws.us_east_1
  bucket   = aws_s3_bucket.cf_logs.id

  rule {
    id     = "expire-old-logs"
    status = "Enabled"
    expiration {
      days = 90
    }
    filter {
      prefix = "cf/"
    }
  }
}

resource "aws_ssm_parameter" "cf_secret" {
  name  = "/${var.name_prefix}/cloudfront/origin-secret"
  type  = "SecureString"
  value = random_password.cf_secret.result
}