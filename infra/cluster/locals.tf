# ==============================================================================
# Shared local values
# ==============================================================================
# Fixed settings for this stack. Change them here, not in the resource files.
# ==============================================================================
locals {
  # Which account and region to deploy into.
  aws = {
    account_id = var.account_id
    region     = "eu-west-2"
  }

  # Names and network layout. The two AZs let the platform survive losing one.
  project = {
    name        = "quizx-aws-distributed-system"
    environment = "quizx-env-sandbox"
    prefix      = "quizx"

    # Public and private subnet ranges, all inside the VPC range.
    vpc_cidr              = "10.0.0.0/16"
    enable_dns_support    = true
    enable_dns_hostnames  = true
    public_subnet_1_cidr  = "10.0.0.0/24"
    public_subnet_2_cidr  = "10.0.1.0/24"
    private_subnet_1_cidr = "10.0.16.0/20"
    private_subnet_2_cidr = "10.0.32.0/20"

    public_subnet_1_az  = "eu-west-2a"
    public_subnet_2_az  = "eu-west-2b"
    private_subnet_1_az = "eu-west-2a"
    private_subnet_2_az = "eu-west-2b"

    # Where the public subnets send traffic that leaves the VPC.
    public_route_cidr = "0.0.0.0/0"

    # Ports the ALB listens on and forwards to.
    alb_port           = 80
    question_app_port  = 4000
    submit_app_port    = 4200
    etl_app_port       = 4001
    moderator_app_port = 4100
    ecr_endpoint_port  = 443
    sqs_port           = 443
    rds_myport_port    = 3306
  }

  # Standard tags. The runner role's IAM rules rely on them.
  common_tags = {
    Project     = local.project.name
    Environment = local.project.environment
    ManagedBy   = "terraform"
  }
}
