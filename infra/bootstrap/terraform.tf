# ==============================================================================
# Terraform settings
# ==============================================================================
# Pins the Terraform CLI and provider versions, and declares the state backend.
#
#   - Terraform >= 1.10 is required for S3-native state locking (use_lockfile).
#   - Providers use pessimistic constraints (~>) so a major upgrade is always a
#     deliberate change. Exact versions and hashes are locked in
#     .terraform.lock.hcl, which is committed.
# ==============================================================================
terraform {
  required_version = ">= 1.10.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.23"
    }

    github = {
      source  = "integrations/github"
      version = "~> 6.13"
    }
  }

  # ----------------------------------------------------------------------------
  # Remote state (partial configuration)
  # ----------------------------------------------------------------------------
  # Bucket, key, region, encryption and locking are supplied at init time so
  # the same code can target any account without hard-coding it:
  #
  #   terraform init -backend-config=backend.hcl
  #
  # See backend.hcl.example. Bootstrap state uses its own key, separate from
  # the main stack in infra/terraform.
  # ----------------------------------------------------------------------------
  backend "s3" {}
}
