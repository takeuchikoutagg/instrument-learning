# 変えられる値。自分用の値は terraform.tfvars（Git に入れない）に書く。見本は terraform.tfvars.example

variable "project_name" {
  description = "作るものの名前の頭に付ける名前"
  type        = string
  default     = "instrument-learning"
}

variable "aws_region" {
  description = "AWS の地域（リージョン）。東京"
  type        = string
  default     = "ap-northeast-1"
}

# ---- ネットワーク（network.tf） ----

variable "vpc_cidr" {
  description = "このアプリ専用のネットワーク（VPC）の住所の範囲"
  type        = string
  default     = "10.0.0.0/16"
}

variable "availability_zones" {
  description = "使うデータセンター（ALB と RDS は2か所以上が必要）"
  type        = list(string)
  default     = ["ap-northeast-1a", "ap-northeast-1c"]
}

variable "public_subnet_cidrs" {
  description = "公開用サブネット（ALB・ECS を置く）の住所の範囲。availability_zones と同じ順番"
  type        = list(string)
  default     = ["10.0.0.0/24", "10.0.1.0/24"]
}

variable "private_subnet_cidrs" {
  description = "非公開用サブネット（RDS を置く。インターネットとつながっていない）の住所の範囲"
  type        = list(string)
  default     = ["10.0.10.0/24", "10.0.11.0/24"]
}

# ---- データの置き場所（database.tf） ----

variable "db_instance_class" {
  description = "RDS の大きさ（いちばん小さいもの）"
  type        = string
  default     = "db.t4g.micro"
}

variable "db_allocated_storage" {
  description = "RDS の保存領域（GB）"
  type        = number
  default     = 20
}

# ---- アプリを動かす場所（ecs.tf） ----

variable "app_image_tag" {
  description = "動かす箱の名札（Git のコミット番号）。ECR に入れた箱と同じものを指定する"
  type        = string
}

variable "app_cpu" {
  description = "箱の力の強さ（1024 = 1 vCPU）。256 = 0.25 vCPU"
  type        = number
  default     = 256
}

variable "app_memory" {
  description = "箱の作業机の広さ（MB）"
  type        = number
  default     = 512
}

# ---- 予算アラート（budgets.tf） ----

variable "alert_email" {
  description = "予算アラートのメールの届け先"
  type        = string
}
