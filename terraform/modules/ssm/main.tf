variable "name_prefix" {
  type = string
}

variable "placeholder_email" {
  type    = string
  default = "uat@example.com"
}

variable "placeholder_auth_secret" {
  type    = string
  default = "REPLACE_ME_UAT_SECRET"
}

locals {
  parameter_prefix = "/${var.name_prefix}"
  # Placeholder SecureStrings. Replace values out of band.
  # ignore_changes on value keeps a later apply from restoring the placeholder.
  # Email and Twilio messaging values must already be valid or the API exits at boot.
  secret_values = {
    JWT_PRIVATE_KEY                = "REPLACE_ME"
    JWT_PUBLIC_KEY                 = "REPLACE_ME"
    AUTH_TOKEN_HASH_SECRET         = var.placeholder_auth_secret
    SMTP_HOST                      = "REPLACE_ME"
    SMTP_USERNAME                  = "REPLACE_ME"
    SMTP_PASSWORD                  = "REPLACE_ME"
    SMTP_FROM_EMAIL                = var.placeholder_email
    AWS_ACCESS_KEY_ID              = "REPLACE_ME"
    AWS_SECRET_ACCESS_KEY          = "REPLACE_ME"
    SES_FROM_EMAIL                 = var.placeholder_email
    TWILIO_ACCOUNT_SID             = "REPLACE_ME"
    TWILIO_AUTH_TOKEN              = "REPLACE_ME"
    TWILIO_MESSAGING_SID           = "MG00000000000000000000000000000000"
    SUMSUB_APP_TOKEN               = "REPLACE_ME"
    SUMSUB_SECRET_KEY              = "REPLACE_ME"
    SUMSUB_WEBHOOK_SECRET          = "REPLACE_ME"
    BELMONEY_GATEWAY_API_KEY       = "REPLACE_ME"
    BELMONEY_GATEWAY_API_USER      = "REPLACE_ME"
    BELMONEY_GATEWAY_API_PASSWORD  = "REPLACE_ME"
    BELMONEY_GATEWAY_SHARED_SECRET = "REPLACE_ME"
    BELMONEY_API_KEY               = "REPLACE_ME"
    BELMONEY_API_SECRET            = "REPLACE_ME"
    BELMONEY_INBOUND_API_KEY       = "REPLACE_ME"
    BELMONEY_INBOUND_PUBLIC_KEY    = "REPLACE_ME"
    VEEM_CLIENT_ID                 = "REPLACE_ME"
    VEEM_CLIENT_SECRET             = "REPLACE_ME"
    BNMB_USER_PASSWORD             = "REPLACE_ME"
    BBAN_PASSWORD                  = "REPLACE_ME"
    SENTRY_DSN                     = "REPLACE_ME"
  }
}

resource "aws_ssm_parameter" "secrets" {
  for_each = local.secret_values

  name  = "${local.parameter_prefix}/${each.key}"
  type  = "SecureString"
  value = each.value

  lifecycle {
    ignore_changes = [value]
  }
}

output "parameter_prefix" {
  value = local.parameter_prefix
}

output "parameter_arns" {
  value = [for p in aws_ssm_parameter.secrets : p.arn]
}
