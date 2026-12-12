# CloudFront opcional para la demostracion DEV.

variable "enable_cloudfront_dev" {
  description = "Habilitar HTTPS mediante CloudFront en DEV"
  type        = bool
  default     = false
}

resource "aws_cloudfront_distribution" "dev" {
  count = var.enable_cloudfront_dev && var.entorno == "dev" && var.deploy_app ? 1 : 0

  enabled             = true
  is_ipv6_enabled     = true
  comment             = "SannaCitas DEV HTTPS"
  price_class         = "PriceClass_100"
  wait_for_deployment = true

  origin {
    domain_name = module.network.alb_dns_name
    origin_id   = "sannacitas-dev-alb"

    custom_origin_config {
      http_port              = 80
      https_port             = 443
      origin_protocol_policy = "http-only"
      origin_ssl_protocols   = ["TLSv1.2"]
    }
  }

  default_cache_behavior {
    target_origin_id       = "sannacitas-dev-alb"
    viewer_protocol_policy = "redirect-to-https"

    allowed_methods = [
      "GET", "HEAD", "OPTIONS",
      "PUT", "POST", "PATCH", "DELETE"
    ]

    cached_methods = ["GET", "HEAD"]

    # Managed-CachingDisabled
    cache_policy_id = "4135ea2d-6df8-44a3-9df3-4b5a84be39ad"

    # Managed-AllViewerExceptHostHeader
    origin_request_policy_id = "b689b0a8-53d0-40ab-baf2-68738e2966ac"

    compress = true
  }

  restrictions {
    geo_restriction {
      restriction_type = "none"
    }
  }

  viewer_certificate {
    cloudfront_default_certificate = true
  }

  tags = {
    Name            = "sannacitas-dev-cloudfront"
    Proyecto        = "SannaCitas"
    Entorno         = "dev"
    ProyectoEntorno = "sannacitas-dev"
  }
}

output "application_https_url" {
  description = "URL HTTPS de SannaCitas DEV"
  value       = var.enable_cloudfront_dev && var.entorno == "dev" && var.deploy_app ? "https://${aws_cloudfront_distribution.dev[0].domain_name}" : null
}
