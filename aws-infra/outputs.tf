output "app_url" {
  value = "http://${aws_eip.app.public_ip}:${var.app_port}"
}

output "instance_id" {
  value = aws_instance.app.id
}

output "github_deploy_role_arn" {
  value = aws_iam_role.github_deploy.arn
}

output "aws_region" {
  value = var.aws_region
}