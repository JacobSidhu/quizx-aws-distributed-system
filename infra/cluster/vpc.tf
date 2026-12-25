# The network everything else lives in. Subnets are in subnets.tf.
resource "aws_vpc" "main" {
  cidr_block = local.project.vpc_cidr

  # EKS needs both for worker nodes to join the cluster.
  enable_dns_support   = local.project.enable_dns_support
  enable_dns_hostnames = local.project.enable_dns_hostnames

  tags = local.common_tags
}
