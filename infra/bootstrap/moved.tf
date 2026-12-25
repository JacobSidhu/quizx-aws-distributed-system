# ==============================================================================
# State refactoring
# ==============================================================================
# Records resource renames so Terraform moves the existing objects in state
# instead of destroying and re-creating them. These blocks can be removed once
# every environment's state has been applied past the rename.
# ==============================================================================

moved {
  from = aws_iam_policy.eks_service_policy
  to   = aws_iam_policy.github_runner_eks
}

moved {
  from = aws_iam_policy.rdb_service_link
  to   = aws_iam_policy.github_runner_rds_service_linked_role
}
