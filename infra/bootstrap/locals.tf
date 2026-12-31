# ==============================================================================
# Locals
# ==============================================================================
# The single place for project settings and derived names. Other files read
# values from here instead of repeating literals.
# ==============================================================================
locals {
  # ----------------------------------------------------------------------------
  # Project settings
  # ----------------------------------------------------------------------------
  project = {
    # Identity and placement
    name        = "quizx-aws-distributed-system"
    prefix      = "quizx"
    environment = "quizx-env-sandbox"
    region      = "eu-west-2"
    account_id  = var.account_id
    managedby   = "terraform"

    # Terraform state of the main stack (infra/terraform). The key must match
    # that stack's backend.hcl. S3-native locking always writes the lock object
    # next to the state, as "<key>.tflock".
    state_bucket_name   = var.state_bucket_name
    main_state_key      = "projects/quizx-aws-distributed-system/terraform/state/main/terraform.tfstate"
    main_state_lock_key = "projects/quizx-aws-distributed-system/terraform/state/main/terraform.tfstate.tflock"

    # IAM identity names
    github_runner_role          = "quizx-github-runner-role"
    eks_service_role            = "quizx-eks-service-role"
    eks_node_group_service_role = "quizx-eks-nodegroup-service-role"
    eks_cluster_admin_role      = "quizx-eks-cluster-admin-role"
    eks_cluster_admin_user      = "quizx-eks-cluster-admin-user"
    ocid_provider_arn           = "arn:aws:iam::${var.account_id}:oidc-provider/token.actions.githubusercontent.com"
  }

  # ----------------------------------------------------------------------------
  # GitHub repository trusted by the AWS OIDC provider
  # ----------------------------------------------------------------------------
  github = {
    owner       = "JacobSidhu"
    repo        = "quizx-aws-distributed-system"
    environment = local.project.environment
  }

  # ----------------------------------------------------------------------------
  # Naming
  # ----------------------------------------------------------------------------
  # Short prefix used to scope IAM permissions by name: SQS
  # queues, ECR repositories and EKS clusters must be named "<name_prefix>-*".
  # ----------------------------------------------------------------------------
  name_prefix = "quizx"

  # Services that need an image repository, named "<prefix>/<service>".
  ecr_services = toset([
    "etl-consumer",
    "flyway",
    "moderate",
    "question-app",
    "submit-app",
  ])

  # The main infrastructure stack keeps its state in the bootstrap bucket.
  main_state_bucket_name = coalesce(local.project.state_bucket_name, local.project.state_bucket_name)

  # ----------------------------------------------------------------------------
  # Tags
  # ----------------------------------------------------------------------------
  # Applied through the AWS provider's default_tags, and matched by the
  # aws:RequestTag / aws:ResourceTag conditions in iam-policy-documents.tf.
  # ----------------------------------------------------------------------------
  common_tags = {
    Project     = local.project.name
    Environment = local.project.environment
    ManagedBy   = "terraform"
  }
}
