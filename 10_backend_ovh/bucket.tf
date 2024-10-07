resource "aws_s3_bucket" "b" {
  bucket = "${var.ovh_public_cloud_project_id}-${var.bucket_name}"
}



/* resource "aws_s3_bucket_public_access_block" "docusaurus_access" {
  bucket = aws_s3_bucket.docusaurus.id

  block_public_acls       = false
  block_public_policy     = false
  ignore_public_acls      = false
  restrict_public_buckets = false
} */