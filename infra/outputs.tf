# 作ったあとに表示する値（秘密の値は表示しない）

output "ecr_repository_url" {
  description = "箱の倉庫（ECR）の住所。箱を送るときに使う"
  value       = aws_ecr_repository.app.repository_url
}

output "uploads_bucket" {
  description = "画像用の S3 の名前"
  value       = aws_s3_bucket.uploads.bucket
}

output "db_endpoint" {
  description = "RDS の住所（VPC の中からしか、つなげない）"
  value       = aws_db_instance.main.address
}

output "alb_dns_name" {
  description = "ALB の住所。合言葉がないと 403 になる（CloudFront を通して使う）"
  value       = aws_lb.main.dns_name
}

output "ecs_cluster_name" {
  description = "ECS のクラスターの名前（ログの確認や、新しい版への入れ替えに使う）"
  value       = aws_ecs_cluster.main.name
}

output "ecs_service_name" {
  description = "ECS のサービスの名前"
  value       = aws_ecs_service.app.name
}

output "app_url" {
  description = "アプリの住所（採用担当者に渡す URL）"
  value       = "https://${aws_cloudfront_distribution.main.domain_name}"
}
