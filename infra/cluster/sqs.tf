# Moderated questions, waiting for the ETL consumer.
resource "aws_sqs_queue" "moderator_queue" {
  name = "${local.project.prefix}-moderator-queue"
}

# Submitted questions, waiting for moderation.
resource "aws_sqs_queue" "submit_queue" {
  name = "${local.project.prefix}-submit-queue"
}
