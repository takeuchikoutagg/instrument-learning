# SSM パラメータストア（鍵の保管箱）：秘密の値を暗号化して保管し、ECS が起動するときにだけ渡す（ecs.tf）
#   値は Terraform がランダムに作る。台帳（状態ファイル）にも記録されるので、台帳は公開禁止・暗号化した S3 に置いている

locals {
  ssm_prefix = "/${local.name}/production"
}

# Rails の鍵（Cookie の改ざんを防ぐなどに使う）。64バイト＝16進数で128文字
resource "random_id" "secret_key_base" {
  byte_length = 64
}

resource "aws_ssm_parameter" "secret_key_base" {
  name        = "${local.ssm_prefix}/SECRET_KEY_BASE"
  description = "Rails secret_key_base"
  type        = "SecureString"
  value       = random_id.secret_key_base.hex
}

# DB の接続先（パスワードを含む）。RDS には暗号化した通信（SSL）でつなぐ
resource "aws_ssm_parameter" "database_url" {
  name        = "${local.ssm_prefix}/DATABASE_URL"
  description = "PostgreSQL connection URL for Rails"
  type        = "SecureString"
  value       = "postgres://${aws_db_instance.main.username}:${random_password.db.result}@${aws_db_instance.main.address}:${aws_db_instance.main.port}/${aws_db_instance.main.db_name}?sslmode=require"
}
