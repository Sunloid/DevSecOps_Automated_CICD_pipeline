output "github_deploy_role_arn" {
  description = "IAM role ARN assumed by GitHub Actions on pushes to main"
  value       = aws_iam_role.github_main_deploy.arn
}

output "s3_bucket_name" {
  description = "Target S3 bucket name for main branch deployments"
  value       = aws_s3_bucket.oidc-bucket-vaultboard.bucket
}