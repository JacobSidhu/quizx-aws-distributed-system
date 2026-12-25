# Control plane. Its API endpoint is reachable only from inside the VPC.
resource "aws_eks_cluster" "main" {
  name     = "${local.project.prefix}-eks"
  role_arn = var.eks_cluster_role_arn
  vpc_config {
    subnet_ids              = [aws_subnet.private_1.id, aws_subnet.private_2.id]
    endpoint_private_access = true
    endpoint_public_access  = false
  }
}

# Worker nodes, in the private subnets.
resource "aws_eks_node_group" "node_group" {
  cluster_name    = aws_eks_cluster.main.name
  node_group_name = "${local.project.prefix}-node-group"
  node_role_arn   = var.eks_node_role_arn
  subnet_ids      = [aws_subnet.private_1.id, aws_subnet.private_2.id]
  instance_types  = ["t3.medium"]
  capacity_type   = "ON_DEMAND"
  scaling_config {
    desired_size = 2
    min_size     = 2
    max_size     = 2
  }
  update_config {
    max_unavailable = 1
  }
  tags = local.common_tags
}
