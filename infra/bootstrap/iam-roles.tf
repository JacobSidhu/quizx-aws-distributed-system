# ==============================================================================
# IAM roles
# ==============================================================================
# The identities that every later stage relies on:
#
#   github_runner           assumed by GitHub Actions (OIDC) to provision the
#                           platform in infra/terraform
#   eks_service             assumed by the EKS control plane
#   eks_node_group_service  assumed by EKS worker nodes (EC2)
#
# Policies are attached in iam-policies.tf. The policy JSON is in
# iam-policy-documents.tf.
# ==============================================================================

# ------------------------------------------------------------------------------
# GitHub Actions OIDC identity provider
# ------------------------------------------------------------------------------
# Lets workflows exchange a short-lived GitHub OIDC token for temporary AWS
# credentials, so no long-lived access keys are stored in GitHub.
# ------------------------------------------------------------------------------
resource "aws_iam_openid_connect_provider" "github" {
  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]
}

# ------------------------------------------------------------------------------
# GitHub runner role
# ------------------------------------------------------------------------------
# Only jobs from this repository (identified by its immutable owner and
# repository IDs) that run in the quizx-env-sandbox environment can assume the
# role. The subject is built in github.tf. Workflows must set
# "environment: quizx-env-sandbox" on every job that uses this role.
# ------------------------------------------------------------------------------
resource "aws_iam_role" "github_runner" {
  name        = local.project.github_runner_role
  description = "Assumed by infra/terraform to provision the QuizX platform"
  tags        = local.common_tags

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = "sts:AssumeRoleWithWebIdentity"
        Principal = {
          Federated = aws_iam_openid_connect_provider.github.arn
        }
        Condition = {
          StringEquals = {
            "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com"
            "token.actions.githubusercontent.com:sub" = local.github_oidc_subject
          }
        }
      }
    ]
  })
}

# ------------------------------------------------------------------------------
# EKS control plane role
# ------------------------------------------------------------------------------
# Trusted only by the EKS service. The ARN is exported in outputs.tf.
# ------------------------------------------------------------------------------
resource "aws_iam_role" "eks_service" {
  name        = local.project.eks_service_role
  description = "Assumed by the QuizX EKS control plane"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Action = "sts:AssumeRole"
      Principal = {
        Service = "eks.amazonaws.com"
      }
    }]
  })
}

# ------------------------------------------------------------------------------
# EKS worker node role
# ------------------------------------------------------------------------------
# Trusted by EC2 so managed node group instances can join the cluster. The ARN
# is exported in outputs.tf.
# ------------------------------------------------------------------------------
resource "aws_iam_role" "eks_node_group_service" {
  name        = local.project.eks_node_group_service_role
  description = "Assumed by QuizX EKS worker nodes"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Action = "sts:AssumeRole"
      Principal = {
        Service = "ec2.amazonaws.com"
      }
    }]
  })
}
