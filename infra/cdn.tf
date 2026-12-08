# CloudFront（正面玄関）：ブラウザが最初に来る場所。https://xxxx.cloudfront.net
#   - HTTPS を受け持つ（独自ドメインは使わないので、証明書は AWS の標準のものを無料で使う）
#   - http で来た人は https に案内する
#   - ALB へは合言葉（X-Origin-Verify。alb.tf）を付けて渡す。合言葉がないと ALB で断られる
#   - キャッシュ（玄関での作り置き）は使わない。ログイン中の人ごとに中身が違うため。
#     画面の部品（JS・CSS）はブラウザ側が1年覚える（Rails の public_file_server の設定）

# AWS が用意している設定：キャッシュしない
data "aws_cloudfront_cache_policy" "disabled" {
  name = "Managed-CachingDisabled"
}

# AWS が用意している設定：ブラウザから届いた情報（Cookie・ホスト名・URL の ? 以降など）を全部 ALB に渡す。
# Rails が「正しい住所（APP_HOSTS）から来た」「ログイン中」と判断できるようにするため。
# あわせて CloudFront が書く情報も渡す。そのうち本当の通信元（CloudFront-Viewer-Address）を、
# Rails が回数制限とログイン記録に使う（backend/app/services/client_ip.rb）
data "aws_cloudfront_origin_request_policy" "all_viewer" {
  name = "Managed-AllViewerAndCloudFrontHeaders-2022-06"
}

locals {
  alb_origin_id = "alb"
}

resource "aws_cloudfront_distribution" "main" {
  enabled         = true
  comment         = local.name
  is_ipv6_enabled = true
  http_version    = "http2and3"
  price_class     = "PriceClass_200" # 日本を含む地域から配信する（いちばん広い範囲より少し安い）

  # 行き先（オリジン）：ALB
  origin {
    origin_id   = local.alb_origin_id
    domain_name = aws_lb.main.dns_name

    custom_origin_config {
      http_port              = 80
      https_port             = 443
      origin_protocol_policy = "http-only" # CloudFront → ALB は AWS の中の通信で、http（80番）
      origin_ssl_protocols   = ["TLSv1.2"]
    }

    # 合言葉を毎回付ける
    custom_header {
      name  = "X-Origin-Verify"
      value = random_password.origin_verify.result
    }
  }

  default_cache_behavior {
    target_origin_id       = local.alb_origin_id
    viewer_protocol_policy = "redirect-to-https"

    # 表示・ログイン・保存・画像のアップロードなど、すべての操作を通す
    allowed_methods = ["GET", "HEAD", "OPTIONS", "PUT", "POST", "PATCH", "DELETE"]
    cached_methods  = ["GET", "HEAD"]
    compress        = true

    cache_policy_id          = data.aws_cloudfront_cache_policy.disabled.id
    origin_request_policy_id = data.aws_cloudfront_origin_request_policy.all_viewer.id
  }

  # 国による制限はしない
  restrictions {
    geo_restriction {
      restriction_type = "none"
    }
  }

  # 証明書は AWS の標準のもの（*.cloudfront.net）
  viewer_certificate {
    cloudfront_default_certificate = true
  }
}
