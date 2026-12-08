# ネットワーク（通り道とファイアウォール）
#
#   インターネット → CloudFront → ALB → ECS → RDS の順でしか通れないようにする
#   - 公開用サブネット：ALB と ECS。インターネットに出入りできる
#   - 非公開用サブネット：RDS。インターネットとはつながっていない
#   - NAT ゲートウェイ（月 $40 前後）は使わない。ECS は公開用サブネットから ECR などに直接取りに行く

locals {
  name     = var.project_name
  app_port = 3000 # Rails（本番用の箱）が待ち受ける番号
  db_port  = 5432 # PostgreSQL
}

# ---------------------------------------------------------------
# VPC（このアプリ専用のネットワーク）
# ---------------------------------------------------------------
resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true # RDS の接続先を名前（xxx.rds.amazonaws.com）で引けるようにする

  tags = { Name = local.name }
}

# インターネットとの出入り口（公開用サブネットだけが使う）
resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = { Name = local.name }
}

# ---------------------------------------------------------------
# サブネット（部屋）。東京の2つのデータセンターに1つずつ
# ---------------------------------------------------------------
resource "aws_subnet" "public" {
  count = length(var.availability_zones)

  vpc_id            = aws_vpc.main.id
  availability_zone = var.availability_zones[count.index]
  cidr_block        = var.public_subnet_cidrs[count.index]

  tags = { Name = "${local.name}-public-${var.availability_zones[count.index]}" }
}

resource "aws_subnet" "private" {
  count = length(var.availability_zones)

  vpc_id            = aws_vpc.main.id
  availability_zone = var.availability_zones[count.index]
  cidr_block        = var.private_subnet_cidrs[count.index]

  tags = { Name = "${local.name}-private-${var.availability_zones[count.index]}" }
}

# ---------------------------------------------------------------
# 道案内の表（ルートテーブル）
# ---------------------------------------------------------------
# 公開用：VPC の外へは、インターネットの出入り口を通る
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }

  tags = { Name = "${local.name}-public" }
}

resource "aws_route_table_association" "public" {
  count = length(aws_subnet.public)

  subnet_id      = aws_subnet.public[count.index].id
  route_table_id = aws_route_table.public.id
}

# 非公開用：VPC の中だけ（外に出る道は作らない）
resource "aws_route_table" "private" {
  vpc_id = aws_vpc.main.id

  tags = { Name = "${local.name}-private" }
}

resource "aws_route_table_association" "private" {
  count = length(aws_subnet.private)

  subnet_id      = aws_subnet.private[count.index].id
  route_table_id = aws_route_table.private.id
}

# ---------------------------------------------------------------
# ファイアウォール（セキュリティグループ）
#   ALB：CloudFront からだけ ／ ECS：ALB からだけ ／ RDS：ECS からだけ
# ---------------------------------------------------------------

# AWS が用意している「CloudFront がオリジン（ALB）につなぎに来るときの住所の一覧」
data "aws_ec2_managed_prefix_list" "cloudfront" {
  name = "com.amazonaws.global.cloudfront.origin-facing"
}

resource "aws_security_group" "alb" {
  name        = "${local.name}-alb"
  description = "ALB: accepts HTTP only from CloudFront"
  vpc_id      = aws_vpc.main.id

  tags = { Name = "${local.name}-alb" }
}

resource "aws_vpc_security_group_ingress_rule" "alb_from_cloudfront" {
  security_group_id = aws_security_group.alb.id
  description       = "HTTP from CloudFront only"
  prefix_list_id    = data.aws_ec2_managed_prefix_list.cloudfront.id
  ip_protocol       = "tcp"
  from_port         = 80
  to_port           = 80
}

resource "aws_vpc_security_group_egress_rule" "alb_to_ecs" {
  security_group_id            = aws_security_group.alb.id
  description                  = "To the app (ECS) only"
  referenced_security_group_id = aws_security_group.ecs.id
  ip_protocol                  = "tcp"
  from_port                    = local.app_port
  to_port                      = local.app_port
}

resource "aws_security_group" "ecs" {
  name        = "${local.name}-ecs"
  description = "ECS: accepts the app port only from the ALB"
  vpc_id      = aws_vpc.main.id

  tags = { Name = "${local.name}-ecs" }
}

resource "aws_vpc_security_group_ingress_rule" "ecs_from_alb" {
  security_group_id            = aws_security_group.ecs.id
  description                  = "App port from the ALB only"
  referenced_security_group_id = aws_security_group.alb.id
  ip_protocol                  = "tcp"
  from_port                    = local.app_port
  to_port                      = local.app_port
}

# ECR（箱の受け取り）・S3（画像）・SSM（秘密の値）・CloudWatch Logs（ログ）は、すべて HTTPS
resource "aws_vpc_security_group_egress_rule" "ecs_to_https" {
  security_group_id = aws_security_group.ecs.id
  description       = "HTTPS to AWS services (ECR, S3, SSM, CloudWatch Logs)"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
}

resource "aws_vpc_security_group_egress_rule" "ecs_to_db" {
  security_group_id            = aws_security_group.ecs.id
  description                  = "To the database (RDS) only"
  referenced_security_group_id = aws_security_group.db.id
  ip_protocol                  = "tcp"
  from_port                    = local.db_port
  to_port                      = local.db_port
}

resource "aws_security_group" "db" {
  name        = "${local.name}-db"
  description = "RDS: accepts PostgreSQL only from ECS"
  vpc_id      = aws_vpc.main.id

  tags = { Name = "${local.name}-db" }
}

resource "aws_vpc_security_group_ingress_rule" "db_from_ecs" {
  security_group_id            = aws_security_group.db.id
  description                  = "PostgreSQL from the app (ECS) only"
  referenced_security_group_id = aws_security_group.ecs.id
  ip_protocol                  = "tcp"
  from_port                    = local.db_port
  to_port                      = local.db_port
}
# RDS からは外に出る必要がないので、出ていける通信の決まりは作らない（何も出ていけない）
