# Project bucket. Bucket names are unique across all AWS accounts.
resource "aws_s3_bucket" "project_bucket" {
  bucket = "${local.project.prefix}-project-bucket"
  tags   = local.common_tags
}

# Block every form of public access.
resource "aws_s3_bucket_public_access_block" "project_bucket" {
  bucket = aws_s3_bucket.project_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}
