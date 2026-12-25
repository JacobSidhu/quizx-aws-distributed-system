resource "aws_lb" "quizx_alb" {
  name               = "${local.project.prefix}-alb"
  internal           = true
  load_balancer_type = "application"

  security_groups = [aws_security_group.alb_sg.id]

  subnets = [
    aws_subnet.public_1.id,
    aws_subnet.public_2.id
  ]

  tags = local.common_tags
}
