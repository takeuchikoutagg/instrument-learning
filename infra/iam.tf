# IAM ロール（社員証）：ECS で動く箱に「何をしてよいか」を渡す
#   - 準備係（タスク実行ロール）：箱を起動する前の準備に使う。ECR から箱を取り出す・ログを書く・秘密の値を読む
#   - アプリ（タスクロール）：起動したアプリ（Rails）が使う。画像用の S3 の読み書きだけ
#   どちらも「このアプリの分だけ」に絞る（ほかの倉庫や秘密の値には手を出せない）

# 「ECS の箱だけがこの社員証を使える」という決まり（2つのロールで共通）
data "aws_iam_policy_document" "ecs_tasks_assume" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["ecs-tasks.amazonaws.com"]
    }
  }
}

# ---------------------------------------------------------------
# 準備係（タスク実行ロール）
# ---------------------------------------------------------------
resource "aws_iam_role" "task_execution" {
  name               = "${local.name}-task-execution"
  assume_role_policy = data.aws_iam_policy_document.ecs_tasks_assume.json
}

data "aws_iam_policy_document" "task_execution" {
  # ECR に入るための一時的な鍵をもらう（この操作は倉庫を指定できない決まりになっている）
  statement {
    sid       = "EcrAuth"
    actions   = ["ecr:GetAuthorizationToken"]
    resources = ["*"]
  }

  # このアプリの倉庫からだけ、箱を取り出す
  statement {
    sid = "EcrPull"
    actions = [
      "ecr:BatchCheckLayerAvailability",
      "ecr:BatchGetImage",
      "ecr:GetDownloadUrlForLayer",
    ]
    resources = [aws_ecr_repository.app.arn]
  }

  # このアプリのロググループにだけ、ログを書く
  statement {
    sid       = "Logs"
    actions   = ["logs:CreateLogStream", "logs:PutLogEvents"]
    resources = ["${aws_cloudwatch_log_group.app.arn}:*"]
  }

  # このアプリの2つの秘密の値だけを読む（secrets.tf）
  statement {
    sid     = "ReadSecrets"
    actions = ["ssm:GetParameters"]
    resources = [
      aws_ssm_parameter.secret_key_base.arn,
      aws_ssm_parameter.database_url.arn,
    ]
  }
}

resource "aws_iam_role_policy" "task_execution" {
  name   = "${local.name}-task-execution"
  role   = aws_iam_role.task_execution.id
  policy = data.aws_iam_policy_document.task_execution.json
}

# ---------------------------------------------------------------
# アプリ（タスクロール）
# ---------------------------------------------------------------
resource "aws_iam_role" "task" {
  name               = "${local.name}-task"
  assume_role_policy = data.aws_iam_policy_document.ecs_tasks_assume.json
}

data "aws_iam_policy_document" "task" {
  # 画像用の S3 の中身の一覧を見る
  statement {
    sid       = "UploadsList"
    actions   = ["s3:ListBucket"]
    resources = [aws_s3_bucket.uploads.arn]
  }

  # 画像用の S3 の画像を読む・置く・消す（プロフィール画像の表示・変更・削除）
  statement {
    sid       = "UploadsReadWrite"
    actions   = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
    resources = ["${aws_s3_bucket.uploads.arn}/*"]
  }
}

resource "aws_iam_role_policy" "task" {
  name   = "${local.name}-task"
  role   = aws_iam_role.task.id
  policy = data.aws_iam_policy_document.task.json
}
