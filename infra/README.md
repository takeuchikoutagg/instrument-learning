# infra：AWS の構成（Terraform）

アプリを AWS（東京リージョン）で公開するための構成を、Terraform のコードで管理しています。
**評価が終わったら `terraform destroy` で全部消す前提**の構成です（下の「評価が終わったら」）。

## 構成

```mermaid
flowchart LR
  User[ブラウザ] -- HTTPS --> CF[CloudFront<br>xxxx.cloudfront.net]
  CF -- "HTTP＋合言葉ヘッダー" --> ALB[ALB]
  subgraph VPC
    subgraph 公開用サブネット
      ALB --> ECS[ECS Fargate<br>Rails＋画面 1つ]
    end
    subgraph 非公開用サブネット
      RDS[(RDS<br>PostgreSQL 17)]
    end
    ECS --> RDS
  end
  ECS --> S3[(S3<br>プロフィール画像)]
  ECS -. 起動時に読む .-> SSM[SSM<br>秘密の値]
  ECR[ECR<br>本番用の箱] -. 箱を取り出す .-> ECS
  User -. 画像は署名付き URL で直接 .-> S3
```

| ファイル | 中身 |
|---|---|
| `network.tf` | VPC、サブネット（公開用・非公開用 各2）、ファイアウォール（CloudFront → ALB → ECS → RDS の順でしか通れない） |
| `ecr.tf` | 本番用の箱の置き場所。名札は Git のコミット番号で上書き禁止、名札付きの箱を5つまで残す |
| `storage.tf` | プロフィール画像用の S3（公開禁止・暗号化・HTTPS 限定）。名前の後ろはランダムな8文字 |
| `database.tf` | RDS（PostgreSQL 17、db.t4g.micro、非公開、暗号化、バックアップ1日） |
| `secrets.tf` | SSM パラメータストア：`SECRET_KEY_BASE`・`DATABASE_URL`（Terraform がランダムに作る） |
| `iam.tf` | ECS 用の IAM ロール2つ（どちらもこのアプリの分だけに権限を絞る） |
| `ecs.tf` | ログ（7日）、ECS クラスター・タスク定義・サービス（箱1つ。失敗したら元の版に戻す） |
| `alb.tf` | ALB。CloudFront だけが知っている合言葉（`X-Origin-Verify` ヘッダー）がない通信は 403 |
| `cdn.tf` | CloudFront（HTTPS、http は https に案内、キャッシュなし、本当の通信元を `CloudFront-Viewer-Address` で渡す） |
| `budgets.tf` | 予算アラート（月 $60。クレジットを引く前の金額で $30・$60・超えそうなときにメール） |

### 工夫したところ

- **入口は CloudFront だけ**：ALB はファイアウォールで CloudFront 以外を通さず、さらに合言葉のヘッダーがない通信を断る。ALB に直接つなごうとしても応答しない
- **秘密の値を人が扱わない**：DB のパスワード・Rails の鍵・合言葉は Terraform がランダムに作り、SSM に暗号化して保管する。ECS は起動時に読み込む。Git にも画面にも出ない
- **権限は最小限**：ECS の IAM ロールは、このアプリの ECR・ログ・SSM の2つの値・画像用 S3 だけを使える
- **費用を抑える**：NAT ゲートウェイ（月 $40 前後）を使わず、ECS を公開用サブネットに置いて ECR などへ直接取りに行く（入ってこられるのは ALB からだけ）。RDS は1か所、Container Insights は使わない
- **止まらない入れ替え**：新しい版は「新しい箱が元気になってから古い箱を止める」。うまく動かなければ自動で元の版に戻す
- **本当の通信元で回数制限**：CloudFront を通ると通信元が CloudFront の住所になるので、CloudFront が教える本当の通信元を Rails が使う（`backend/app/services/client_ip.rb`）

## 料金の目安（東京、1ドル＝150円）

| もの | 月額 |
|---|---|
| ALB | $18〜20 |
| RDS（db.t4g.micro・20GB） | $15〜17 |
| 公開用の IPv4 アドレス（ALB 2つ・ECS 1つ） | 約 $11 |
| ECS Fargate（0.25 vCPU・0.5GB） | 約 $9 |
| ECR・S3・SSM・CloudWatch Logs・CloudFront・Budgets | $1〜2 |
| **合計** | **約 $54〜59（約8,000〜9,000円）／月、1日 約270〜300円** |

無料クレジットの範囲で動かし、評価が終わったら消します。

## 準備（最初の1回）

必要なもの：AWS CLI v2、Terraform 1.10 以上、Docker。`aws configure` で東京リージョンの IAM ユーザーを設定しておく。

```bash
# 1. 台帳（Terraform の状態ファイル）を置く S3 を作る。infra/backend.hcl も作られる（Git に入れない）
infra/bootstrap/create-state-bucket.sh

# 2. Terraform を使える状態にする
cd infra
terraform init -backend-config=backend.hcl

# 3. 自分用の値を書く（Git に入れない）。app_image_tag と alert_email を書き換える
cp terraform.tfvars.example terraform.tfvars
```

## はじめて作るとき

ECS が動くには ECR に箱が入っている必要があるので、**ECR だけ先に作る → 箱を入れる → 残りを作る**の順にする。

```bash
cd infra

# 1. ECR だけ作る
terraform apply -target=aws_ecr_repository.app -target=aws_ecr_lifecycle_policy.app

# 2. 本番用の箱を作って ECR に入れる（リポジトリのルートで。名札は main の最新のコミット番号）
cd ..
TAG=$(git rev-parse --short=12 HEAD)
REPO=$(terraform -chdir=infra output -raw ecr_repository_url)
aws ecr get-login-password | docker login --username AWS --password-stdin "${REPO%%/*}"
docker build --pull --platform linux/amd64 -t "$REPO:$TAG" .
docker push "$REPO:$TAG"

# 3. terraform.tfvars の app_image_tag を $TAG にして、残りを作る（15〜20分）
cd infra
terraform plan
terraform apply

# 4. アプリの URL
terraform output app_url
```

起動すると `bin/docker-entrypoint` が DB の準備・器具の取り込み・サンプルユーザーの作成をしてから Rails を立ち上げる。

## 新しい版を出すとき

```bash
# main を最新にしてから、上の「2」と同じ手順で新しい名札の箱を ECR に入れる
# terraform.tfvars の app_image_tag を新しい名札にして
cd infra
terraform apply   # ECS のタスク定義が新しい版になり、止まらずに入れ替わる
```

`docker build` には `--pull` を付ける（土台の箱も最新にして、OS の部品の弱点が直った版を入れるため）。

## 動いているかの確認

```bash
# ECS の箱の数と入れ替えの状態
aws ecs describe-services --cluster instrument-learning --services instrument-learning \
  --query 'services[0].{running:runningCount,rollout:deployments[0].rolloutState}'

# アプリのログ（直近30分）
aws logs tail /ecs/instrument-learning --since 30m

# ALB から見て元気か
aws elbv2 describe-target-health --target-group-arn \
  $(aws elbv2 describe-target-groups --names instrument-learning --query 'TargetGroups[0].TargetGroupArn' --output text)
```

## 弱点の検査（ECR）

箱を ECR に入れると、OS の部品の弱点を自動で検査する。1回の push で「名札付きの目次」と「名札のない中身」が入り、検査されるのは中身のほう。

```bash
D=$(aws ecr describe-images --repository-name instrument-learning \
  --query 'sort_by(imageDetails[?artifactMediaType==`application/vnd.oci.image.config.v1+json`],&imagePushedAt)[-1].imageDigest' --output text)
aws ecr describe-image-scan-findings --repository-name instrument-learning --image-id imageDigest=$D \
  --query 'imageScanFindings.findingSeverityCounts'
```

2026-12-09 時点では、直った版がまだない OS の部品の弱点（tiff・poppler・imagemagick・libxml2 など）が残っている。どれもこのアプリの処理からは使われない（画像のアップロードは中身を見て JPEG・PNG・WebP 以外を断るので、TIFF・PDF は読み込まれない）。Debian が直した版を出したら、`--pull` を付けて箱を作り直し、新しい版を出せば直る。

## 作り直すとき

`terraform destroy` で消したあとも、上の「はじめて作るとき」の手順でもう一度作れる（30〜40分）。ただし次のものは変わる。

- **アプリの URL**（`xxxx.cloudfront.net` の xxxx）。渡してある URL は使えなくなる
- DB の中身（器具とサンプルユーザーは起動時に自動で入り直す。登録したユーザー・習得状況・画像は消える）
- パスワード・鍵・合言葉（自動で作り直される）

URL を人に渡している間は消さずに置いておき、終わってから消す。

## 評価が終わったら（片付け）

1. **AWS 上のものを全部消す**（最後の DB のバックアップは取らない設定）

   ```bash
   cd infra
   terraform destroy
   ```

2. **台帳の S3 を消す**（`terraform destroy` では消えない。中の古い版もまとめて消す）

   ```bash
   BUCKET=$(grep bucket backend.hcl | cut -d'"' -f2)
   aws s3api delete-objects --bucket "$BUCKET" --delete "$(aws s3api list-object-versions --bucket "$BUCKET" \
     --query '{Objects: [Versions, DeleteMarkers][][].{Key: Key, VersionId: VersionId}}' --output json)"
   aws s3api delete-bucket --bucket "$BUCKET"
   ```

3. **IAM ユーザーから `AdministratorAccess` を外す**（AWS の画面：IAM → ユーザー → 許可 → 削除）
4. **翌日以降に、請求の画面で料金が増えていないことを確かめる**（AWS の画面：請求とコスト管理）

## Git に入れないもの

`backend.hcl`（アカウント番号入り）、`terraform.tfvars`（メールアドレス）、`*.tfstate`（台帳）、`.terraform/` は `.gitignore` 済み。見本は `backend.hcl.example`・`terraform.tfvars.example`。
