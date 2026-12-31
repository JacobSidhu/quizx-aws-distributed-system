# ==============================================================================
# ECR
# ==============================================================================
# One image repository per service. They live in bootstrap so that destroying
# the cluster stack never deletes images. force_delete is left as false, so a
# repository that still holds images cannot be deleted by accident.
# ==============================================================================
resource "aws_ecr_repository" "service" {
  for_each = local.ecr_services

  name                 = "${local.project.prefix}/${each.key}"
  image_tag_mutability = "IMMUTABLE"

  image_scanning_configuration {
    scan_on_push = true
  }

  tags = local.common_tags
}

# Rules run in priority order. The "any" rule must have the highest number.
resource "aws_ecr_lifecycle_policy" "service" {
  for_each = aws_ecr_repository.service

  repository = each.value.name

  policy = jsonencode({
    rules = [
      {
        rulePriority = 1
        description  = "Expire untagged images after 7 days"
        selection = {
          tagStatus   = "untagged"
          countType   = "sinceImagePushed"
          countUnit   = "days"
          countNumber = 7
        }
        action = { type = "expire" }
      },
      {
        rulePriority = 2
        description  = "Keep the 30 most recent images"
        selection = {
          tagStatus   = "any"
          countType   = "imageCountMoreThan"
          countNumber = 30
        }
        action = { type = "expire" }
      }
    ]
  })
}
