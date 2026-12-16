# ==============================================================================
# Providers
# ==============================================================================

# ------------------------------------------------------------------------------
# AWS
# ------------------------------------------------------------------------------
# Bootstrap runs with the caller's own credentials. It cannot assume the GitHub
# runner role, because this stack is what creates that role.
#
#   - allowed_account_ids stops an apply against the wrong account if the
#     wrong AWS profile is active.
#   - default_tags puts the standard Project / Environment / ManagedBy tags on
#     every taggable resource. The tag-based IAM conditions in
#     iam-policy-documents.tf rely on those tags.
# ------------------------------------------------------------------------------
provider "aws" {
  region              = local.project.region
  allowed_account_ids = [local.project.account_id]

  default_tags {
    tags = local.common_tags
  }
}

# ------------------------------------------------------------------------------
# GitHub
# ------------------------------------------------------------------------------
# There is no provider block. The provider is configured from the environment:
#
#   GITHUB_TOKEN  token allowed to manage environments and secrets on the repo
#   GITHUB_OWNER  (optional) the account that owns the repository
#
# Used by github.tf to look up repository IDs and to manage the deployment
# environment.
# ------------------------------------------------------------------------------
