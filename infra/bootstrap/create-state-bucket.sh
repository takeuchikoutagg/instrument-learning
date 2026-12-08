#!/bin/bash
# Terraform の状態ファイル（台帳）を置く S3 バケットを作る。最初の1回だけ実行する。
# 台帳の置き場所は Terraform 自身では作れないので、AWS CLI で作る。何度実行しても同じ結果になる。
#
#   使い方：infra/bootstrap/create-state-bucket.sh
#   作ったあと：infra/backend.hcl（Git には入れない）にバケット名を書き出す
set -euo pipefail

REGION="ap-northeast-1"
ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
# S3 の名前は世界で1つなので、アカウント番号を付けて重ならないようにする
BUCKET="instrument-learning-tfstate-${ACCOUNT_ID}"

if aws s3api head-bucket --bucket "$BUCKET" > /dev/null 2>&1; then
  echo "バケットはもうあります：$BUCKET"
else
  echo "バケットを作ります：$BUCKET"
  aws s3api create-bucket --bucket "$BUCKET" --region "$REGION" \
    --create-bucket-configuration LocationConstraint="$REGION" > /dev/null
fi

echo "公開を完全に禁止します"
aws s3api put-public-access-block --bucket "$BUCKET" --public-access-block-configuration \
  BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true

echo "暗号化します（S3 が管理する鍵）"
aws s3api put-bucket-encryption --bucket "$BUCKET" --server-side-encryption-configuration \
  '{"Rules":[{"ApplyServerSideEncryptionByDefault":{"SSEAlgorithm":"AES256"},"BucketKeyEnabled":true}]}'

echo "バージョン管理を有効にします（台帳を壊しても前の状態に戻せる）"
aws s3api put-bucket-versioning --bucket "$BUCKET" --versioning-configuration Status=Enabled

echo "HTTPS 以外の通信を断ります"
aws s3api put-bucket-policy --bucket "$BUCKET" --policy "$(cat <<POLICY
{
  "Version": "2012-10-17",
  "Statement": [{
    "Sid": "DenyInsecureTransport",
    "Effect": "Deny",
    "Principal": "*",
    "Action": "s3:*",
    "Resource": ["arn:aws:s3:::${BUCKET}", "arn:aws:s3:::${BUCKET}/*"],
    "Condition": { "Bool": { "aws:SecureTransport": "false" } }
  }]
}
POLICY
)"

# Terraform に台帳の置き場所を教えるファイル。アカウント番号を含むので Git には入れない（.gitignore 済み）
BACKEND_FILE="$(cd "$(dirname "$0")/.." && pwd)/backend.hcl"
cat > "$BACKEND_FILE" <<HCL
bucket       = "${BUCKET}"
key          = "instrument-learning/terraform.tfstate"
region       = "${REGION}"
encrypt      = true
use_lockfile = true
HCL
echo "書き出しました：infra/backend.hcl"
echo "完了。次は infra で terraform init -backend-config=backend.hcl を実行してください"
