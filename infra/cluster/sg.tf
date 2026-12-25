resource "aws_security_group" "alb_sg" {
  name        = "${local.project.prefix}-alb"
  description = "Security group for the internal ALB"
  vpc_id      = aws_vpc.main.id

  ingress {
    description = "HTTP from inside the VPC"
    from_port   = local.project.alb_port
    to_port     = local.project.alb_port
    protocol    = "tcp"
    cidr_blocks = [local.project.vpc_cidr]
  }

  egress {
    description = "Forward requests to the question app"
    from_port   = local.project.question_app_port
    to_port     = local.project.question_app_port
    protocol    = "tcp"
    cidr_blocks = [local.project.vpc_cidr]
  }

  egress {
    description = "Forward requests to the submit app"
    from_port   = local.project.submit_app_port
    to_port     = local.project.submit_app_port
    protocol    = "tcp"
    cidr_blocks = [local.project.vpc_cidr]
  }

  tags = local.common_tags
}

# Lets the nodes reach the interface endpoints over HTTPS.
resource "aws_security_group" "endpoint_sg" {
  name        = "${local.project.prefix}-vpc-endpoints"
  description = "Security group for the interface VPC endpoints"
  vpc_id      = aws_vpc.main.id

  ingress {
    description = "HTTPS from inside the VPC"
    from_port   = local.project.https_port
    to_port     = local.project.https_port
    protocol    = "tcp"
    cidr_blocks = [local.project.vpc_cidr]
  }

  tags = local.common_tags
}
