# Moderated questions, waiting for the ETL consumer.
resource "aws_sqs_queue" "moderator_queue" {
  name = "${local.project.prefix}-moderator-queue"
  tags = local.common_tags
}

# Submitted questions, waiting for moderation.
resource "aws_sqs_queue" "submit_queue" {
  name = "${local.project.prefix}-submit-queue"
  tags = local.common_tags
}
