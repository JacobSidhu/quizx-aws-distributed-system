# ==============================================================================
# GitHub
# ==============================================================================
# The GitHub side of the OIDC trust: repository lookups and the deployment
# environment that workflows run in.
# ==============================================================================

# ------------------------------------------------------------------------------
# Repository lookups
# ------------------------------------------------------------------------------
# Numeric owner and repository IDs do not change. Using them in the OIDC subject
# means a deleted and re-created repository with the same name is not trusted.
# ------------------------------------------------------------------------------
data "github_user" "this" {
  username = local.github.owner
}

data "github_repository" "this" {
  full_name = "${local.github.owner}/${local.github.repo}"
}

locals {
  # OIDC "sub" claim for jobs that run in the deployment environment.
  github_oidc_subject = "repo:${local.github.owner}@${data.github_user.this.id}/${local.github.repo}@${data.github_repository.this.repo_id}:environment:${local.github.environment}"
}

# ------------------------------------------------------------------------------
# Deployment environment
# ------------------------------------------------------------------------------
# Only branches that match the environment's custom branch policies can deploy
# to it.
# ------------------------------------------------------------------------------
resource "github_repository_environment" "quizx_env_sandbox" {
  repository  = local.github.repo
  environment = local.github.environment

  deployment_branch_policy {
    protected_branches     = false
    custom_branch_policies = true
  }
}

# Exposes the target account ID to workflows in this environment.
resource "github_actions_environment_secret" "aws_account_id" {
  repository  = local.github.repo
  environment = local.github.environment
  secret_name = "AWS_ACCOUNT_ID"
  value       = local.project.account_id
}
