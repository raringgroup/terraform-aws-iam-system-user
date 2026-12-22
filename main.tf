## ----------------------------------------------------------------------------
## Copyright 2026 Raring Group LLC
## Copyright 2017-2022 Cloud Posse, LLC
##
## Licensed under the Apache License, Version 2.0 (the "License");
## you may not use this file except in compliance with the License.
## You may obtain a copy of the License at
##
##     http://www.apache.org/licenses/LICENSE-2.0
##
## Unless required by applicable law or agreed to in writing, software
## distributed under the License is distributed on an "AS IS" BASIS,
## WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
## See the License for the specific language governing permissions and
## limitations under the License.
##
## Modified from upstream terraform-aws-iam-system-user (https://github.com/cloudposse/terraform-aws-iam-system-user) by Raring Group LLC.
## ----------------------------------------------------------------------------

locals {
  username              = join("", aws_iam_user.default.*.name)
  create_iam_access_key = module.context.enabled && var.create_iam_access_key
  ssm_enabled           = var.ssm_enabled && local.create_iam_access_key

  key_id_ssm_path        = "/system_user/${local.username}/access_key_id"
  secret_ssm_path        = "/system_user/${local.username}/secret_access_key"
  smtp_password_ssm_path = "/system_user/${local.username}/ses_smtp_password"
}

# Defines a user that should be able to write to you test bucket
resource "aws_iam_user" "default" {
  count                = module.context.enabled ? 1 : 0
  name                 = module.context.id
  path                 = var.path
  force_destroy        = var.force_destroy
  tags                 = module.context.tags
  permissions_boundary = var.permissions_boundary
}

# Generate API credentials
resource "aws_iam_access_key" "default" {
  count = module.context.enabled && local.create_iam_access_key ? 1 : 0
  user  = local.username
}

# policies -- inline and otherwise
locals {
  inline_policies_map = merge(
    var.inline_policies_map,
    { for i in var.inline_policies : md5(i) => i }
  )
  policy_arns_map = merge(
    var.policy_arns_map,
    { for i in var.policy_arns : i => i }
  )
}

resource "aws_iam_user_policy" "inline_policies" {
  #bridgecrew:skip=BC_AWS_IAM_16:Skipping `Ensure IAM policies are attached only to groups or roles` check because this module intentionally attaches IAM policy directly to a user.
  for_each = module.context.enabled ? local.inline_policies_map : {}
  lifecycle {
    create_before_destroy = true
  }
  name_prefix = module.context.id
  user        = local.username
  policy      = each.value
}

resource "aws_iam_user_policy_attachment" "policies" {
  #bridgecrew:skip=BC_AWS_IAM_16:Skipping `Ensure IAM policies are attached only to groups or roles` check because this module intentionally attaches IAM policy directly to a user.
  for_each = module.context.enabled ? local.policy_arns_map : {}
  lifecycle {
    create_before_destroy = true
  }
  user       = local.username
  policy_arn = each.value
}

## SSM Parameter Store: the access key, the secret and, optionally, the SES SMTP password.
## The for_each keys hold no secret; the secrets are looked up in local.ssm_values.
locals {
  ssm_parameters = local.ssm_enabled ? merge(
    {
      (local.key_id_ssm_path) = {
        source      = "access_key_id"
        description = "The AWS_ACCESS_KEY_ID for the ${local.username} user."
      }
      (local.secret_ssm_path) = {
        source      = "secret_access_key"
        description = "The AWS_SECRET_ACCESS_KEY for the ${local.username} user."
      }
    },
    var.ssm_ses_smtp_password_enabled ? {
      (local.smtp_password_ssm_path) = {
        source      = "ses_smtp_password"
        description = "The AWS_SECRET_ACCESS_KEY converted into an SES SMTP password for the ${local.username} user."
      }
    } : {}
  ) : {}

  ssm_values = local.ssm_enabled ? {
    access_key_id     = aws_iam_access_key.default[0].id
    secret_access_key = aws_iam_access_key.default[0].secret
    ses_smtp_password = aws_iam_access_key.default[0].ses_smtp_password_v4
  } : {}
}

resource "aws_ssm_parameter" "default" {
  for_each = var.ssm_ignore_value_changes ? {} : local.ssm_parameters

  name        = each.key
  description = each.value.description
  type        = "SecureString"
  key_id      = var.ssm_kms_key_id
  value       = local.ssm_values[each.value.source]
  overwrite   = true
  tags        = module.context.tags
}

## Same parameters, for when ssm_ignore_value_changes is true: the value is not updated after creation.
## lifecycle ignore_changes cannot be conditional, so this is a second resource.
resource "aws_ssm_parameter" "ignore_value_changes" {
  for_each = var.ssm_ignore_value_changes ? local.ssm_parameters : {}

  name        = each.key
  description = each.value.description
  type        = "SecureString"
  key_id      = var.ssm_kms_key_id
  value       = local.ssm_values[each.value.source]
  overwrite   = true
  tags        = module.context.tags

  lifecycle {
    ignore_changes = [value]
  }
}


#locals {
#  encrypted_credentials               = <<EOF
#AWS_ACCESS_KEY_ID=${try(join("", local.access_key.*.id), "")}
#AWS_SECRET_ACCESS_KEY=${try(join("", local.access_key.*.secret), "")}
#EOF
#  pgp_key_is_keybase                  = length(regexall("keybase:", var.pgp_key)) > 0 ? true : false
#  keybase_credentials_pgp_message     = local.pgp_key_is_keybase ? templatefile("${path.module}/templates/keybase_credentials_pgp_message.txt", { encrypted_credentials = local.encrypted_credentials }) : ""
#  keybase_credentials_decrypt_command = local.pgp_key_is_keybase ? templatefile("${path.module}/templates/keybase_credentials_decrypt_command.sh", { encrypted_credentials = local.encrypted_credentials }) : ""
#}
