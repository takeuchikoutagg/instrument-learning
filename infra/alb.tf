# ALB（受付）：CloudFront から届いた通信を ECS の箱に案内する
#   - ファイアウォールで CloudFront からの通信だけを受け付ける（network.tf）
#   - さらに、CloudFront だけが知っている合言葉（X-Origin-Verify ヘッダー）が付いた通信だけを通す。
#     ほかの人が自分で CloudFront を作って、この ALB に直接つなごうとしても入れない
#   - HTTPS は CloudFront が受け持つ。CloudFront → ALB は AWS の中の通信で、HTTP（80番）

# 合言葉。Terraform がランダムに作る（B-6 で CloudFront にも同じものを付けさせる）
resource "random_password" "origin_verify" {
  length  = 40
  special = false
}

resource "aws_lb" "main" {
  name               = local.name
  load_balancer_type = "application"
  internal           = false # インターネット向け（CloudFront からつなぐため）
  subnets            = aws_subnet.public[*].id
  security_groups    = [aws_security_group.alb.id]

  # 形のおかしいヘッダーは捨てる
  drop_invalid_header_fields = true
}

# ---------------------------------------------------------------
# 行き先（ターゲットグループ）：ECS の箱の 3000番
# ---------------------------------------------------------------
resource "aws_lb_target_group" "app" {
  name        = local.name
  port        = local.app_port
  protocol    = "HTTP"
  vpc_id      = aws_vpc.main.id
  target_type = "ip" # Fargate の箱は、住所（IP アドレス）で登録する

  # 30秒ごとに /up を見て、箱が元気かを確かめる
  health_check {
    path                = "/up"
    matcher             = "200"
    interval            = 30
    timeout             = 5
    healthy_threshold   = 2
    unhealthy_threshold = 3
  }

  # 新しい版に入れ替えるとき、古い箱への通信が終わるのを待つ時間（初期値の5分は長いので30秒）
  deregistration_delay = 30
}

# ---------------------------------------------------------------
# 受け口（リスナー）：80番
# ---------------------------------------------------------------
resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.main.arn
  port              = 80
  protocol          = "HTTP"

  # 合言葉がない通信は断る
  default_action {
    type = "fixed-response"

    fixed_response {
      content_type = "text/plain"
      message_body = "Forbidden"
      status_code  = "403"
    }
  }
}

# 合言葉が合っている通信だけを ECS に案内する
resource "aws_lb_listener_rule" "from_cloudfront" {
  listener_arn = aws_lb_listener.http.arn
  priority     = 1

  condition {
    http_header {
      http_header_name = "X-Origin-Verify"
      values           = [random_password.origin_verify.result]
    }
  }

  action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.app.arn
  }
}
