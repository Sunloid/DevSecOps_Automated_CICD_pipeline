resource "aws_iam_openid_connect_provider" "github" {
  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]
}

data "aws_iam_policy_document" "github_oidc_assume_role" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [aws_iam_openid_connect_provider.github.arn]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values   = ["repo:Sunloid/DevSecOps_Automated_CICD_pipeline:ref:refs/heads/main"]
    }
  }
}

resource "aws_iam_role" "github_main_deploy" {
  name               = "github-actions-main-deploy"
  assume_role_policy = data.aws_iam_policy_document.github_oidc_assume_role.json
}

data "aws_iam_policy_document" "s3_website_deploy" {
  statement {
    effect = "Allow"
    actions = [
      "s3:ListBucket",
      "s3:GetBucketLocation"
    ]
    resources = [aws_s3_bucket.oidc-bucket-vaultboard.arn]
  }

  statement {
    effect = "Allow"
    actions = [
      "s3:PutObject",
      "s3:GetObject",
      "s3:DeleteObject"
    ]
    resources = ["${aws_s3_bucket.oidc-bucket-vaultboard.arn}/*"]
  }
}

resource "aws_iam_role_policy" "s3_website_deploy" {
  name   = "s3-website-deploy"
  role   = aws_iam_role.github_main_deploy.id
  policy = data.aws_iam_policy_document.s3_website_deploy.json
}