# ECR（箱の倉庫）：段階A で作った本番用の箱（Docker イメージ）を置く

resource "aws_ecr_repository" "app" {
  name = local.name

  # 箱には Git のコミット番号を名札として付ける。同じ名札での上書きは禁止して、どの版が動いているかをはっきりさせる
  image_tag_mutability = "IMMUTABLE"

  # 箱を入れたときに、中の部品に弱点がないかを自動で調べる（無料の検査）
  image_scanning_configuration {
    scan_on_push = true
  }

  encryption_configuration {
    encryption_type = "AES256"
  }

  # 評価後の terraform destroy で、箱が残っていても倉庫ごと消せるようにする
  force_delete = true
}

# 古い箱は、新しいほうから5つだけ残して自動で消す（保管料を抑えるため）
resource "aws_ecr_lifecycle_policy" "app" {
  repository = aws_ecr_repository.app.name

  policy = jsonencode({
    rules = [{
      rulePriority = 1
      description  = "Keep only the 5 most recent images"
      selection = {
        tagStatus   = "any"
        countType   = "imageCountMoreThan"
        countNumber = 5
      }
      action = { type = "expire" }
    }]
  })
}
