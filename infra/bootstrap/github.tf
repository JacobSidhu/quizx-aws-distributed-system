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

# Allows main to deploy to the environment. Jobs from branches without a policy
# here are rejected before they reach AWS.
resource "github_repository_environment_deployment_policy" "main" {
  repository     = local.github.repo
  environment    = github_repository_environment.quizx_env_sandbox.environment
  branch_pattern = "main"
}

# Lets infra.yml plan from the v4 branch. The environment grants the runner role,
# so code pushed to this branch gets the same AWS access as main.
resource "github_repository_environment_deployment_policy" "feature_aws_v4" {
  repository     = local.github.repo
  environment    = github_repository_environment.quizx_env_sandbox.environment
  branch_pattern = "feature/aws-v4"
}

# Exposes the target account ID to workflows in this environment.
resource "github_actions_environment_secret" "aws_account_id" {
  repository  = local.github.repo
  environment = local.github.environment
  secret_name = "AWS_ACCOUNT_ID"
  value       = local.project.account_id
}

# Passes the GitHub runner role ARN to workflows in this environment.
# infra.yml and app.yml read it as secrets.AWS_DEPLOY_ROLE_ARN for
# aws-actions/configure-aws-credentials. An environment secret overrides a
# repository secret of the same name, so jobs in this environment always get
# the role that this stack manages.
resource "github_actions_environment_secret" "aws_deploy_role_arn" {
  repository  = local.github.repo
  environment = github_repository_environment.quizx_env_sandbox.environment
  secret_name = "AWS_DEPLOY_ROLE_ARN"
  value       = aws_iam_role.github_runner.arn
}

# State location of the cluster stack (infra/cluster). Workflows pass these to
# "terraform init" as -backend-config values, in place of the git-ignored
# backend.hcl.
resource "github_actions_environment_secret" "cluster_bucket_name" {
  repository  = local.github.repo
  environment = github_repository_environment.quizx_env_sandbox.environment
  secret_name = "CLUSTER_BUCKET_NAME"
  value       = local.project.state_bucket_name
}

resource "github_actions_environment_secret" "cluster_bucket_key" {
  repository  = local.github.repo
  environment = github_repository_environment.quizx_env_sandbox.environment
  secret_name = "CLUSTER_BUCKET_KEY"
  value       = local.project.main_state_key
}

# EKS role ARNs, passed to infra/cluster as TF_VAR_<name> by the workflows.
resource "github_actions_environment_secret" "eks_cluster_role_arn" {
  repository  = local.github.repo
  environment = github_repository_environment.quizx_env_sandbox.environment
  secret_name = "EKS_CLUSTER_ROLE_ARN"
  value       = aws_iam_role.eks_service.arn
}

resource "github_actions_environment_secret" "eks_node_role_arn" {
  repository  = local.github.repo
  environment = github_repository_environment.quizx_env_sandbox.environment
  secret_name = "EKS_NODE_ROLE_ARN"
  value       = aws_iam_role.eks_node_group_service.arn
}

# Where app.yml pushes images. Neither value is sensitive, so they are
# variables, which stay readable in logs.
resource "github_actions_environment_variable" "ecr_registry" {
  repository    = local.github.repo
  environment   = github_repository_environment.quizx_env_sandbox.environment
  variable_name = "ECR_REGISTRY"
  value         = "${local.project.account_id}.dkr.ecr.${local.project.region}.amazonaws.com"
}

resource "github_actions_environment_variable" "aws_region" {
  repository    = local.github.repo
  environment   = github_repository_environment.quizx_env_sandbox.environment
  variable_name = "AWS_REGION"
  value         = local.project.region
}
