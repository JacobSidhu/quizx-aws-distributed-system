# Groups are declared without rules. The rules are separate resources below, so
# that two groups can refer to each other without a dependency cycle.

# The internal load balancer.
resource "aws_security_group" "alb_sg" {
  name        = "${local.project.prefix}-alb"
  description = "Security group for the internal ALB"
  vpc_id      = aws_vpc.main.id
  tags        = local.common_tags
}

# One group per application.
resource "aws_security_group" "question_node_sg" {
  name        = "${local.project.prefix}-question-node-sg"
  description = "Security group for the question app nodes"
  vpc_id      = aws_vpc.main.id
  tags        = local.common_tags
}

resource "aws_security_group" "submit_node_sg" {
  name        = "${local.project.prefix}-submit-node-sg"
  description = "Security group for the submit app nodes"
  vpc_id      = aws_vpc.main.id
  tags        = local.common_tags
}

resource "aws_security_group" "moderator_sg" {
  name        = "${local.project.prefix}-moderator-node-sg"
  description = "Security group for the moderator nodes"
  vpc_id      = aws_vpc.main.id
  tags        = local.common_tags
}

# Interface VPC endpoints.
resource "aws_security_group" "sqs_endpoint_sg" {
  name        = "${local.project.prefix}-sqs-endpoint-sg"
  description = "Security group for the SQS interface endpoint"
  vpc_id      = aws_vpc.main.id
  tags        = local.common_tags
}

resource "aws_security_group" "ecr_endpoint_sg" {
  name        = "${local.project.prefix}-vpc-endpoints"
  description = "Security group for the interface VPC endpoints"
  vpc_id      = aws_vpc.main.id
  tags        = local.common_tags
}

# The database.
resource "aws_security_group" "rds_sg" {
  name        = "${local.project.prefix}-rds-sg"
  description = "Security group for the RDS MySQL instance"
  vpc_id      = aws_vpc.main.id
  tags        = local.common_tags
}

# The only traffic that does not come from another group.
resource "aws_vpc_security_group_ingress_rule" "alb_http" {
  security_group_id = aws_security_group.alb_sg.id
  description       = "HTTP from inside the VPC"
  cidr_ipv4         = local.project.vpc_cidr
  from_port         = local.project.alb_port
  to_port           = local.project.alb_port
  ip_protocol       = "tcp"
  tags              = local.common_tags
}

# Each connection becomes an egress rule on "from" and an ingress rule on "to".
locals {
  # Short names used by sg_connections.
  sg_ids = {
    alb          = aws_security_group.alb_sg.id
    question     = aws_security_group.question_node_sg.id
    submit       = aws_security_group.submit_node_sg.id
    moderator    = aws_security_group.moderator_sg.id
    sqs_endpoint = aws_security_group.sqs_endpoint_sg.id
    endpoints    = aws_security_group.ecr_endpoint_sg.id
    rds          = aws_security_group.rds_sg.id
  }

  # Who may open a connection to whom, and on which port.
  sg_connections = {
    alb_to_question        = { from = "alb", to = "question", port = local.project.question_app_port, description = "ALB to the question app" }
    alb_to_submit          = { from = "alb", to = "submit", port = local.project.submit_app_port, description = "ALB to the submit app" }
    alb_to_moderator       = { from = "alb", to = "moderator", port = local.project.moderator_app_port, description = "ALB to the moderator app" }
    question_to_rds        = { from = "question", to = "rds", port = local.project.rds_myport_port, description = "Question app to MySQL" }
    question_to_endpoints  = { from = "question", to = "endpoints", port = local.project.ecr_endpoint_port, description = "Question nodes to the VPC endpoints" }
    submit_to_endpoints    = { from = "submit", to = "endpoints", port = local.project.ecr_endpoint_port, description = "Submit nodes to the VPC endpoints" }
    submit_to_sqs          = { from = "submit", to = "sqs_endpoint", port = local.project.sqs_port, description = "Submit app to SQS" }
    moderator_to_endpoints = { from = "moderator", to = "endpoints", port = local.project.ecr_endpoint_port, description = "Moderator nodes to the VPC endpoints" }
    moderator_to_sqs       = { from = "moderator", to = "sqs_endpoint", port = local.project.sqs_port, description = "Moderator app to SQS" }
  }
}

resource "aws_vpc_security_group_egress_rule" "connection" {
  for_each = local.sg_connections

  security_group_id            = local.sg_ids[each.value.from]
  referenced_security_group_id = local.sg_ids[each.value.to]
  description                  = each.value.description
  from_port                    = each.value.port
  to_port                      = each.value.port
  ip_protocol                  = "tcp"
  tags                         = local.common_tags
}

resource "aws_vpc_security_group_ingress_rule" "connection" {
  for_each = local.sg_connections

  security_group_id            = local.sg_ids[each.value.to]
  referenced_security_group_id = local.sg_ids[each.value.from]
  description                  = each.value.description
  from_port                    = each.value.port
  to_port                      = each.value.port
  ip_protocol                  = "tcp"
  tags                         = local.common_tags
}
