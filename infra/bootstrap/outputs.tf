# ==============================================================================
# Outputs
# ==============================================================================
# EKS role ARNs and image repository URLs.
# ==============================================================================

output "eks_cluster_role_arn" {
  description = "ARN of the IAM role assumed by the EKS control plane"
  value       = aws_iam_role.eks_service.arn
}

output "eks_node_role_arn" {
  description = "ARN of the IAM role assumed by EKS worker nodes"
  value       = aws_iam_role.eks_node_group_service.arn
}

output "ecr_repository_urls" {
  description = "Image repository URL for each service"
  value       = { for name, repo in aws_ecr_repository.service : name => repo.repository_url }
}
