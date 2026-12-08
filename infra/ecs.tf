# ECS（アプリを動かす場所）：段階A で作った本番用の箱を、Fargate（サーバーの管理がいらない方式）で1つ動かす
#   起動すると bin/docker-entrypoint が DB の準備・器具の取り込み・サンプルユーザーの作成をしてから Rails を立ち上げる

locals {
  # Rails に入ってよいホスト名（APP_HOSTS）。CloudFront の住所（xxxx.cloudfront.net。cdn.tf）
  app_host = aws_cloudfront_distribution.main.domain_name
}

# ---------------------------------------------------------------
# ログの置き場所（CloudWatch Logs）。Rails のログが届く。7日で自動で消す
# ---------------------------------------------------------------
resource "aws_cloudwatch_log_group" "app" {
  name              = "/ecs/${local.name}"
  retention_in_days = 7
}

# ---------------------------------------------------------------
# クラスター（箱を動かす場所のまとまり）
# ---------------------------------------------------------------
resource "aws_ecs_cluster" "main" {
  name = local.name

  # 詳しい監視（Container Insights）は料金がかかるので使わない
  setting {
    name  = "containerInsights"
    value = "disabled"
  }
}

# ---------------------------------------------------------------
# タスク定義（箱をどう動かすかの指示書）
# ---------------------------------------------------------------
resource "aws_ecs_task_definition" "app" {
  family                   = local.name
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc"
  cpu                      = var.app_cpu
  memory                   = var.app_memory
  execution_role_arn       = aws_iam_role.task_execution.arn # 準備係（iam.tf）
  task_role_arn            = aws_iam_role.task.arn           # アプリ（iam.tf）

  runtime_platform {
    operating_system_family = "LINUX"
    cpu_architecture        = "X86_64" # 箱を作るときは --platform linux/amd64 を付ける（段階C）
  }

  container_definitions = jsonencode([{
    name      = "app"
    image     = "${aws_ecr_repository.app.repository_url}:${var.app_image_tag}"
    essential = true

    portMappings = [{
      containerPort = local.app_port
      protocol      = "tcp"
    }]

    # ふつうの設定値（秘密ではないもの）
    environment = [
      { name = "APP_HOSTS", value = local.app_host },
      { name = "AWS_S3_BUCKET", value = aws_s3_bucket.uploads.bucket },
      { name = "AWS_REGION", value = var.aws_region },
      { name = "RAILS_LOG_LEVEL", value = "info" },
      # CloudFront の後ろで動いている印。本当の通信元を CloudFront-Viewer-Address から読む（backend/app/services/client_ip.rb）
      { name = "TRUST_CLOUDFRONT_VIEWER_ADDRESS", value = "1" },
    ]

    # 秘密の値。起動するときに SSM（secrets.tf）から取り出して渡す。指示書には中身は書かれない
    secrets = [
      { name = "SECRET_KEY_BASE", valueFrom = aws_ssm_parameter.secret_key_base.arn },
      { name = "DATABASE_URL", valueFrom = aws_ssm_parameter.database_url.arn },
    ]

    # ログは CloudWatch Logs に送る
    logConfiguration = {
      logDriver = "awslogs"
      options = {
        "awslogs-group"         = aws_cloudwatch_log_group.app.name
        "awslogs-region"        = var.aws_region
        "awslogs-stream-prefix" = "app"
      }
    }
  }])
}

# ---------------------------------------------------------------
# サービス（指示書どおりの箱を、決めた数だけ動かし続ける。止まったら自動で作り直す）
# ---------------------------------------------------------------
resource "aws_ecs_service" "app" {
  name            = local.name
  cluster         = aws_ecs_cluster.main.id
  task_definition = aws_ecs_task_definition.app.arn
  desired_count   = 1
  launch_type     = "FARGATE"

  network_configuration {
    subnets         = aws_subnet.public[*].id
    security_groups = [aws_security_group.ecs.id]
    # 公開用の住所を付ける。NAT ゲートウェイを使わずに ECR・SSM などへ直接取りに行くため。
    # 入ってこられるのは ALB からだけ（network.tf のファイアウォール）
    assign_public_ip = true
  }

  # ALB の行き先（alb.tf）に、この箱を登録する
  load_balancer {
    target_group_arn = aws_lb_target_group.app.arn
    container_name   = "app"
    container_port   = local.app_port
  }

  # 新しい版にするときは、新しい箱が元気になってから古い箱を止める（止まる時間を作らない）
  deployment_minimum_healthy_percent = 100
  deployment_maximum_percent         = 200

  # 新しい版がうまく動かなければ、自動で元の版に戻す
  deployment_circuit_breaker {
    enable   = true
    rollback = true
  }

  # 起動時に DB の準備などをするので、元気かどうかの判定は2分待ってから始める
  health_check_grace_period_seconds = 120

  # ALB の受け口ができてから作る
  depends_on = [aws_lb_listener.http]
}
