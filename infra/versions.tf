# Terraform と、使う道具（プロバイダー）の版。台帳（状態ファイル）の置き場所
terraform {
  # use_lockfile（S3 だけで同時実行を止める仕組み）を使うため 1.10 以上
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
    # DB のパスワードや Rails の鍵をランダムに作る
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }

  # 台帳は S3 に置く。バケット名などは backend.hcl（Git に入れない）で渡す
  #   terraform init -backend-config=backend.hcl
  backend "s3" {}
}

provider "aws" {
  region = var.aws_region

  # 作るものすべてに付ける名札。AWS の画面や請求で、このアプリのものだと分かるようにする
  default_tags {
    tags = {
      Project   = var.project_name
      ManagedBy = "terraform"
    }
  }
}
