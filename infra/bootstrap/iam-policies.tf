# ==============================================================================
# IAM policies and attachments
# ==============================================================================
# Each customer-managed policy wraps one document from iam-policy-documents.tf.
# There is one policy per AWS service, so each stays small enough to review on
# its own and within the IAM managed-policy size limit.
#
#   1. GitHub runner      Terraform state and deployment checks
#   2. GitHub runner      per-service provisioning permissions
#   3. EKS                AWS-managed policies for the control plane and nodes
# ==============================================================================

# ------------------------------------------------------------------------------
# 1. GitHub runner: Terraform run prerequisites
# ------------------------------------------------------------------------------
# What a run needs before it can provision anything: state access and a few
# tag-scoped deployment checks.
# ------------------------------------------------------------------------------

# Main stack state object and its S3 lock file.
resource "aws_iam_policy" "github_runner_terraform_state" {
  name        = "${local.project.prefix}-github-runner-terraform-state-policy"
  description = "Permissions for Terraform to read and write its S3 state and lock files"
  policy      = jsonencode(local.github_runner_terraform_state_policy_document)
  tags        = local.common_tags
}

# Certificate wait, security group lookup, and temporary SSH rules.
resource "aws_iam_policy" "github_runner_deployment" {
  name        = "${local.project.prefix}-github-runner-deployment-policy"
  description = "Permissions for deployment checks and temporary SSH rules on project security groups"
  policy      = jsonencode(local.github_runner_deployment_policy_document)
  tags        = local.common_tags
}

# ------------------------------------------------------------------------------
# 2. GitHub runner: per-service provisioning
# ------------------------------------------------------------------------------
# One policy per AWS service the platform uses. Most are locked to the
# deployment region and to resources named "<name_prefix>-*" or carrying the
# project tags.
# ------------------------------------------------------------------------------

# Networking and compute: EC2, VPC, subnets, routing, security groups, key pairs.
resource "aws_iam_policy" "github_runner_ec2" {
  name        = "${local.name_prefix}-github-runner-ec2-policy"
  description = "Permissions for Terraform to manage EC2, VPC, networking, security groups, and key pairs"
  policy      = jsonencode(local.github_runner_ec2_policy_document)
  tags        = local.common_tags
}

# VPC endpoints.
resource "aws_iam_policy" "github_runner_vpcendpoint" {
  name        = "${local.project.prefix}-github-runner-vpcendpoint-policy"
  description = "Permissions for Terraform to manage VPC endpoints"
  policy      = jsonencode(local.github_runner_vpc_endpoint_policy_document)
  tags        = local.common_tags
}

# Application Load Balancers, target groups, listeners, and rules.
resource "aws_iam_policy" "github_runner_elbv2" {
  name        = "${local.project.prefix}-github-runner-elbv2-policy"
  description = "Permissions for Terraform to manage Elastic Load Balancing resources"
  policy      = jsonencode(local.github_runner_elbv2_policy_document)
  tags        = local.common_tags
}

# API Gateway resources in the deployment region.
resource "aws_iam_policy" "github_runner_apigateway" {
  name        = "${local.project.prefix}-github-runner-apigateway-policy"
  description = "Permissions for Terraform to manage API Gateway v2 resources"
  policy      = jsonencode(local.github_runner_apigateway_policy_document)
  tags        = local.common_tags
}

# ACM certificates for the optional custom domain (tag-scoped).
resource "aws_iam_policy" "github_runner_acm" {
  name        = "${local.project.prefix}-github-runner-acm-policy"
  description = "Permissions for Terraform to manage and validate ACM certificates"
  policy      = jsonencode(local.github_runner_acm_policy_document)
  tags        = local.common_tags
}

# SQS queues for submitted and moderated questions (name- and tag-scoped).
resource "aws_iam_policy" "github_runner_sqs" {
  name        = "${local.project.prefix}-github-runner-sqs-policy"
  description = "Permissions for Terraform to manage project SQS queues"
  policy      = jsonencode(local.github_runner_sqs_policy_document)
  tags        = local.common_tags
}

# RDS instances, subnet groups, and snapshots.
resource "aws_iam_policy" "github_runner_rds" {
  name        = "${local.project.prefix}-github-runner-rds-policy"
  description = "Permissions for Terraform to manage QuizX RDS resources"
  policy      = jsonencode(local.github_runner_rds_policy_document)
  tags        = local.common_tags
}

# Image push to the service repositories in ecr.tf.
resource "aws_iam_policy" "github_runner_ecr" {
  name        = "${local.project.prefix}-github-runner-ecr-policy"
  description = "Push images to the QuizX ECR repositories"
  policy      = jsonencode(local.github_runner_ecr_policy_document)
  tags        = local.common_tags
}

# KMS keys (tag-scoped).
resource "aws_iam_policy" "github_runner_kms" {
  name        = "${local.project.prefix}-github-runner-kms-policy"
  description = "Permissions for Terraform to manage QuizX KMS keys"
  policy      = jsonencode(local.github_runner_kms_policy_document)
  tags        = local.common_tags
}

# Secrets Manager secrets (name-scoped).
resource "aws_iam_policy" "github_runner_secretsmanager" {
  name        = "${local.project.prefix}-github-runner-secretsmanager-policy"
  description = "Permissions for Terraform to manage QuizX secrets"
  policy      = jsonencode(local.github_runner_secretsmanager_policy_document)
  tags        = local.common_tags
}

# S3 project buckets (name-scoped).
resource "aws_iam_policy" "github_runner_s3" {
  name        = "${local.project.prefix}-github-runner-s3-policy"
  description = "Permissions for Terraform to manage QuizX S3 buckets"
  policy      = jsonencode(local.github_runner_s3_policy_document)
  tags        = local.common_tags
}

# EKS clusters and node groups, plus passing the bootstrap EKS roles.
resource "aws_iam_policy" "github_runner_eks" {
  name        = "${local.project.prefix}-github-runner-eks-policy"
  description = "Permissions for Terraform to manage EKS clusters and node groups"
  policy      = jsonencode(local.github_runner_eks_policy_document)
  tags        = local.common_tags
}

# First-use creation of the ELB and API Gateway service-linked roles.
resource "aws_iam_policy" "github_runner_service_linked_roles" {
  name        = "${local.project.prefix}-github-runner-service-linked-roles-policy"
  description = "Allow first-use creation of the ELB and API Gateway service-linked roles"
  policy      = jsonencode(local.github_runner_service_linked_roles_policy_document)
  tags        = local.common_tags
}

# First-use creation of the RDS service-linked role.
resource "aws_iam_policy" "github_runner_rds_service_linked_role" {
  name        = "${local.project.prefix}-github-runner-rds-service-linked-role-policy"
  description = "Allow first-use creation of the RDS service-linked role"
  policy      = jsonencode(local.github_runner_rds_service_linked_role_policy_document)
  tags        = local.common_tags
}

# Attaches every policy in sections 1 and 2 to the GitHub runner role.
resource "aws_iam_role_policy_attachment" "github_runner" {
  for_each = {
    terraform_state      = aws_iam_policy.github_runner_terraform_state.arn
    deployment           = aws_iam_policy.github_runner_deployment.arn
    ec2                  = aws_iam_policy.github_runner_ec2.arn
    vpc_endpoint         = aws_iam_policy.github_runner_vpcendpoint.arn
    elbv2                = aws_iam_policy.github_runner_elbv2.arn
    apigateway           = aws_iam_policy.github_runner_apigateway.arn
    acm                  = aws_iam_policy.github_runner_acm.arn
    sqs                  = aws_iam_policy.github_runner_sqs.arn
    rds                  = aws_iam_policy.github_runner_rds.arn
    ecr                  = aws_iam_policy.github_runner_ecr.arn
    kms                  = aws_iam_policy.github_runner_kms.arn
    secretsmanager       = aws_iam_policy.github_runner_secretsmanager.arn
    s3                   = aws_iam_policy.github_runner_s3.arn
    eks                  = aws_iam_policy.github_runner_eks.arn
    service_linked_roles = aws_iam_policy.github_runner_service_linked_roles.arn
    rds_service_role     = aws_iam_policy.github_runner_rds_service_linked_role.arn
  }

  role       = aws_iam_role.github_runner.name
  policy_arn = each.value
}

# ------------------------------------------------------------------------------
# 3. EKS
# ------------------------------------------------------------------------------
# AWS-managed policies the EKS control plane and worker nodes require. Nodes
# get pull-only ECR access and cannot push images.
# ------------------------------------------------------------------------------
resource "aws_iam_role_policy_attachment" "eks_cluster" {
  role       = aws_iam_role.eks_service.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEKSClusterPolicy"
}

resource "aws_iam_role_policy_attachment" "eks_nodes_worker" {
  role       = aws_iam_role.eks_node_group_service.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEKSWorkerNodePolicy"
}

resource "aws_iam_role_policy_attachment" "eks_nodes_CNI" {
  role       = aws_iam_role.eks_node_group_service.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEKS_CNI_Policy"
}

resource "aws_iam_role_policy_attachment" "eks_nodes_ecr" {
  role       = aws_iam_role.eks_node_group_service.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryPullOnly"
}
