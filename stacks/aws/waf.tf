###############################################################################
# CloudFront WAFv2 WebACL for demo.honua.io (us-east-1, scope = CLOUDFRONT).
#
# Provides edge rate limiting and AWS managed-rule baseline protection in front
# of the public demo CDN while keeping GIS-payload rules in Count mode so
# legitimate GeoServices `where=1=1`, CQL2/OData filters, GeoJSON POSTs, and
# SDK/CLI requests without browser User-Agent headers never false-positive.
#
# Mirrors the proven GIS-safe rule overrides in honua-marketplace's Launch Stack
# CloudFormation template (GIS_PAYLOAD_COUNTS).
###############################################################################

locals {
  demo_waf_common_count_rules = [
    "SizeRestrictions_BODY",
    "SizeRestrictions_QUERYSTRING",
    "CrossSiteScripting_BODY",
    "CrossSiteScripting_QUERYARGUMENTS",
    "GenericLFI_BODY",
    "GenericRFI_QUERYARGUMENTS",
    "GenericRFI_BODY",
    "NoUserAgent_HEADER",
  ]

  demo_waf_sqli_count_rules = [
    "SQLi_QUERYARGUMENTS",
    "SQLi_BODY",
    "SQLiExtendedPatterns_QUERYARGUMENTS",
    "SQLi_URIPATH",
  ]
}

resource "aws_wafv2_web_acl" "demo" {
  #checkov:skip=CKV2_AWS_31: CloudWatch metrics and sampled requests are enabled; full WAF access logging (Firehose/S3/CW Logs) is omitted for the low-budget public demo environment.
  count    = var.enable_demo_waf ? 1 : 0
  provider = aws.us_east_1

  name        = "${var.name_prefix}-${var.environment}-cloudfront-waf"
  description = "GIS-safe edge WAFv2 WebACL for demo.honua.io CloudFront distribution"
  scope       = "CLOUDFRONT"

  default_action {
    allow {}
  }

  rule {
    name     = "rate-limit-per-ip"
    priority = 10

    action {
      block {}
    }

    statement {
      rate_based_statement {
        limit              = var.waf_rate_limit_per_5min
        aggregate_key_type = "IP"
      }
    }

    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "${var.name_prefix}-${var.environment}-waf-rate-limit"
      sampled_requests_enabled   = true
    }
  }

  rule {
    name     = "aws-managed-ip-reputation"
    priority = 20

    override_action {
      none {}
    }

    statement {
      managed_rule_group_statement {
        name        = "AWSManagedRulesAmazonIpReputationList"
        vendor_name = "AWS"
      }
    }

    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "${var.name_prefix}-${var.environment}-waf-ip-reputation"
      sampled_requests_enabled   = true
    }
  }

  rule {
    name     = "aws-managed-known-bad-inputs"
    priority = 30

    override_action {
      none {}
    }

    statement {
      managed_rule_group_statement {
        name        = "AWSManagedRulesKnownBadInputsRuleSet"
        vendor_name = "AWS"
      }
    }

    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "${var.name_prefix}-${var.environment}-waf-known-bad-inputs"
      sampled_requests_enabled   = true
    }
  }

  rule {
    name     = "aws-managed-common-gis-safe"
    priority = 40

    override_action {
      none {}
    }

    statement {
      managed_rule_group_statement {
        name        = "AWSManagedRulesCommonRuleSet"
        vendor_name = "AWS"

        dynamic "rule_action_override" {
          for_each = local.demo_waf_common_count_rules

          content {
            name = rule_action_override.value
            action_to_use {
              count {}
            }
          }
        }
      }
    }

    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "${var.name_prefix}-${var.environment}-waf-common"
      sampled_requests_enabled   = true
    }
  }

  rule {
    name     = "aws-managed-linux"
    priority = 50

    override_action {
      none {}
    }

    statement {
      managed_rule_group_statement {
        name        = "AWSManagedRulesLinuxRuleSet"
        vendor_name = "AWS"
      }
    }

    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "${var.name_prefix}-${var.environment}-waf-linux"
      sampled_requests_enabled   = true
    }
  }

  rule {
    name     = "aws-managed-sqli-gis-safe"
    priority = 60

    override_action {
      none {}
    }

    statement {
      managed_rule_group_statement {
        name        = "AWSManagedRulesSQLiRuleSet"
        vendor_name = "AWS"

        dynamic "rule_action_override" {
          for_each = local.demo_waf_sqli_count_rules

          content {
            name = rule_action_override.value
            action_to_use {
              count {}
            }
          }
        }
      }
    }

    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "${var.name_prefix}-${var.environment}-waf-sqli"
      sampled_requests_enabled   = true
    }
  }

  visibility_config {
    cloudwatch_metrics_enabled = true
    metric_name                = "${var.name_prefix}-${var.environment}-waf"
    sampled_requests_enabled   = true
  }

  tags = local.common_tags
}
