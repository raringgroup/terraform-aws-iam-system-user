## ----------------------------------------------------------------------------
## Copyright 2026 Raring Group LLC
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
## ----------------------------------------------------------------------------
##
##  examples/complete/main.tf
##
##  Resources created by this module.
## ----------------------------------------------------------------------------

provider "aws" {
  region = var.region
}

provider "awsutils" {
  region = var.region
}

module "iam_system_user" {
  #checkov:skip=CKV_AWS_273:skipping 'Ensure access is controlled through SSO and not AWS IAM defined users'
  source = "../../"

  force_destroy = true
  pgp_key       = ""

  context = module.context.self
}
