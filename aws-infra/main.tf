resource "aws_s3_bucket" "oidc-bucket-vaultboard" {
    bucket = "oidc-bucket-vaultboard"
    tags = {
        Name = "vaultboard"
    }
}

resource "aws_s3_bucket_public_access_block" "oidc-bucket-vaultboard-public-access-block" {
    bucket = aws_s3_bucket.oidc-bucket-vaultboard.id
    
    block_public_acls       = true
    block_public_policy     = true
    ignore_public_acls      = true
    restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "oidc-bucket-vaultboard-server-side-encryption-configuration" {
    bucket = aws_s3_bucket.oidc-bucket-vaultboard.id 
    rule {
        apply_server_side_encryption_by_default {
            sse_algorithm = "AES256"
        }
    }
}