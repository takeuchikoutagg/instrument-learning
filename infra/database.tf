# RDS（データの金庫）：PostgreSQL 17
#   - 非公開用サブネットに置き、ECS からしか入れない（network.tf のファイアウォール）
#   - 評価後の terraform destroy で、中身も一緒に消える（最後のバックアップは取らない。2026-12-08 決定）

# どの部屋（サブネット）に置けるか。RDS は2か所以上のデータセンターが必要
resource "aws_db_subnet_group" "main" {
  name       = local.name
  subnet_ids = aws_subnet.private[*].id

  tags = { Name = local.name }
}

# DB のパスワード。Terraform がランダムに作る（人は考えない・どこにも書かない）。
# 接続先の URL に入れるので、記号は使わず英数字だけにする
resource "random_password" "db" {
  length  = 32
  special = false
}

resource "aws_db_instance" "main" {
  identifier     = local.name
  engine         = "postgres"
  engine_version = "17"
  instance_class = var.db_instance_class

  allocated_storage = var.db_allocated_storage
  storage_type      = "gp3"
  storage_encrypted = true # 保存するデータを暗号化する

  db_name  = "instrument_learning_production"
  username = "app"
  password = random_password.db.result

  db_subnet_group_name   = aws_db_subnet_group.main.name
  vpc_security_group_ids = [aws_security_group.db.id]
  publicly_accessible    = false # インターネットからはつなげない
  multi_az               = false # 置く場所は1か所（2か所だと料金が倍になる）

  backup_retention_period    = 1 # 自動バックアップは1日分
  auto_minor_version_upgrade = true

  # 評価後に terraform destroy で消すときに、最後のバックアップを取らず、削除の保護もかけない
  skip_final_snapshot = true
  deletion_protection = false
  apply_immediately   = true

  tags = { Name = local.name }
}
