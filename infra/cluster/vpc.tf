# The network everything else lives in. Subnets are in subnets.tf.
resource "aws_vpc" "main" {
  cidr_block = var.networking.vpc_cidr

  # EKS needs both for worker nodes to join the cluster.
  enable_dns_support   = var.networking.enable_dns_support
  enable_dns_hostnames = var.networking.enable_dns_hostnames

  tags = local.common_tags
}
