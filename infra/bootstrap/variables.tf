# ==============================================================================
# Input variables
# ==============================================================================
# Only values that differ between accounts, or that should not be committed,
# are inputs. Everything else is fixed in locals.tf.
#
# Supply them from the git-ignored terraform.tfvars (see
# terraform.tfvars.example), or as TF_VAR_<name> environment variables in CI.
# ==============================================================================

variable "account_id" {
  description = "AWS account ID where the resources will be created"
  type        = string

  validation {
    condition     = can(regex("^[0-9]{12}$", var.account_id))
    error_message = "account_id must be a 12-digit AWS account ID."
  }
}

variable "state_bucket_name" {
  description = "Name of the S3 bucket for Terraform state storage"
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9.-]{3,63}$", var.state_bucket_name))
    error_message = "state_bucket_name must be a valid S3 bucket name."
  }
}
