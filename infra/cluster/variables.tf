# Values that are not committed. Everything else is in locals.tf.
# Set them in terraform.tfvars locally, or as TF_VAR_<name> in CI.

# The provider refuses to run against any other account.
variable "account_id" {
  description = "AWS account ID where the resources will be created"
  type        = string

  validation {
    condition     = can(regex("^[0-9]{12}$", var.account_id))
    error_message = "account_id must be a 12-digit AWS account ID."
  }
}

# IAM roles created by infra/bootstrap.
variable "eks_cluster_role_arn" {
  description = "ARN of the IAM role for the EKS control plane"
  type        = string
}

variable "eks_node_role_arn" {
  description = "ARN of the IAM role for EKS worker nodes"
  type        = string
}
