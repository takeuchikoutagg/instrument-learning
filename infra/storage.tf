# S3（画像の保管庫）：プロフィール画像（Active Storage の保存先）
#   公開は完全に禁止。画像は Rails が付ける「期限付きの見せてよい合図（署名付き URL）」があるときだけ見られる

# S3 の名前の後ろに付けるランダムな8文字。S3 の名前は世界で1つなので、重ならないようにする。
# アカウント番号は使わない（画像の URL は S3 の名前そのものなので、利用者のブラウザから見えてしまうため）
resource "random_id" "uploads_suffix" {
  byte_length = 4
}

resource "aws_s3_bucket" "uploads" {
  bucket = "${local.name}-uploads-${random_id.uploads_suffix.hex}"

  # 評価後の terraform destroy で、画像が残っていてもまとめて消せるようにする
  force_destroy = true
}

resource "aws_s3_bucket_public_access_block" "uploads" {
  bucket = aws_s3_bucket.uploads.id

  block_public_acls       = true
  ignore_public_acls      = true
  block_public_policy     = true
  restrict_public_buckets = true
}

# 置いたファイルの持ち主は、常にこのアカウント（ACL は使わない）
resource "aws_s3_bucket_ownership_controls" "uploads" {
  bucket = aws_s3_bucket.uploads.id

  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "uploads" {
  bucket = aws_s3_bucket.uploads.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
    bucket_key_enabled = true
  }
}

# HTTPS 以外の通信を断る
resource "aws_s3_bucket_policy" "uploads" {
  bucket = aws_s3_bucket.uploads.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid       = "DenyInsecureTransport"
      Effect    = "Deny"
      Principal = "*"
      Action    = "s3:*"
      Resource  = [aws_s3_bucket.uploads.arn, "${aws_s3_bucket.uploads.arn}/*"]
      Condition = { Bool = { "aws:SecureTransport" = "false" } }
    }]
  })

  # 公開の禁止を先に設定してから、この決まりを付ける
  depends_on = [aws_s3_bucket_public_access_block.uploads]
}
