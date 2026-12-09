# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## プロジェクト概要

新人スタッフが手術器具の名称を覚えるための学習Webアプリ。習得状況は自己申告制で、個人の進捗を可視化する。転職用ポートフォリオも兼ねており、URLで公開して採用担当者が実際に触れる状態にする。

仕様の正本は [docs/requirements.md](docs/requirements.md)、作り方の正本は [docs/design.md](docs/design.md)。仕様や実装に関わる作業の前に必ず読むこと。画面の見た目・文言・動きは [prototype/index.html](prototype/index.html) を**前提**にする（承認済みのプロトタイプを、本物の API につないで再現する）。

## 技術スタック（決定済み）

- 画面：React＋TypeScript（Vite）、Tailwind CSS
- サーバー：Ruby on Rails 8（APIモード）
- データベース：PostgreSQL
- 画面とAPIは同じドメインから配信する（ログイン状態を安定させるため）
- 開発環境：Docker（docker compose）
- テスト：サーバー側 RSpec ／ 画面側 Vitest＋Testing Library ／ GitHub Actions（`.github/workflows/ci.yml`）で自動実行。backend・frontend・docker・terraform の4つすべてが ✅ でないと main にマージできない
- 本番：AWS（CloudFront・ALB・ECS Fargate・RDS・S3）を Terraform（`infra/`）で管理。公開中の URL は https://d1mf7mi56ljw1j.cloudfront.net

## コマンド

リポジトリのルートで実行する。

```bash
docker compose up                                               # 起動（DB＋Rails＋画面）。画面は http://localhost:5173 で開く
docker compose run --rm backend bin/rails db:prepare            # DBの作成・マイグレーション（開発用）
docker compose run --rm -e RAILS_ENV=test backend bin/rails db:prepare  # DBの作成（テスト用。サンプルデータは入らない）
docker compose run --rm backend bin/rails instruments:import    # 器具・診療科をCSV（backend/db/seeds/）から取り込む。何度実行してもよい
docker compose run --rm backend bin/rails db:seed               # 器具の取り込み＋サンプルユーザー9人と習得状況を入れる（何度実行してもよい）
docker compose run --rm backend bin/rails demo_users:cleanup    # 作ってから24時間を過ぎたデモ用ユーザーを削除する
docker compose run --rm backend bundle exec rspec               # サーバー側のテストをすべて実行
docker compose run --rm backend bundle exec rspec spec/models/user_spec.rb      # 1ファイルだけ実行
docker compose run --rm backend bundle exec rspec spec/models/user_spec.rb:10   # 指定した行のテストだけ実行
docker compose run --rm backend bin/rubocop                     # コードの書き方の確認
docker compose run --rm backend bin/brakeman                    # セキュリティの確認
docker compose run --rm backend bin/ci                          # RuboCop・bundler-audit・Brakeman・RSpec をまとめて実行（CI と同じ確認）
```

Gem を追加したら `docker compose run --rm backend bundle install` を実行する。

画面（`frontend/`）：

```bash
docker compose run --rm --no-deps frontend npm test                           # 画面のテストをすべて実行（Vitest）
docker compose run --rm --no-deps frontend npx vitest run src/pages/LoginPage.test.tsx   # 1ファイルだけ実行
docker compose run --rm --no-deps frontend npx vitest run -t "空欄で送ると"    # 名前で絞って実行
docker compose run --rm --no-deps frontend npm run lint                       # ESLint
docker compose run --rm --no-deps frontend npm run typecheck                  # 型チェック
docker compose run --rm --no-deps frontend npm run build                      # ビルド
```

ライブラリを追加するときは `docker compose run --rm --no-deps frontend npm install <名前>` を使う（`node_modules` は Docker のボリュームにある）。
TypeScript は 6.0 系を使う（ESLint の TypeScript 対応である typescript-eslint が、まだ 7 に対応していないため）。

AWS の構成（`infra/`、Terraform）。手元の Terraform・AWS CLI を使う（Docker ではない）。作り方・新しい版の出し方・片付けの手順は [infra/README.md](infra/README.md)。

```bash
terraform -chdir=infra fmt -check -recursive                    # 書き方の確認（CI と同じ）
terraform -chdir=infra validate                                 # 書き間違いの確認
terraform -chdir=infra plan                                     # 何が変わるかの確認（読み取りだけ）
```

`terraform apply`・`terraform destroy` は料金や公開中のアプリに関わるので、必ずユーザーに確認してから実行する。AWS のアカウント番号・パスワード・鍵は画面に出さない（出力は伏せ字にする）。`infra/backend.hcl`・`infra/terraform.tfvars`・台帳は Git に入れない。

## 設計上の重要な約束事

複数のファイルにまたがって守る必要があるルール。

- **1つの器具は複数の診療科に所属できる（多対多）。** 一覧表示・件数・習得率の集計では、共通器具を重複して数えない。
- **習得状況はユーザー×器具で1つだけ持つ。** 診療科ごとに別々には持たない。器具情報とは別のテーブルで管理する。
- **器具名・器具数・診療科をソースコードに固定値で書かない。** データを追加するだけで、一覧・検索・ホーム画面・絞り込み条件に反映されること。
- 新しい器具は、既存ユーザーにとって「未習得」として扱う（習得レコードが無ければ未習得）。
- **ユーザーが変更できるのは自分の習得状況とプロフィールだけ。** 器具データの変更や他人の習得状況の変更は、画面だけでなくAPI側でも拒否する。APIはリクエストで `user_id` を受け付けず、常にログイン中のユーザーの分だけを書き換える。
- **チームの概念はない。** みんなの習得人数は全ユーザーで数え、自分とサンプルユーザーも含める。「デモで試す」で作られた自分以外のデモ用ユーザーは、人数にもユーザー一覧にも含めない。
- 他のユーザーのニックネーム・プロフィール画像・進捗・習得済みの器具は、ログインしている全ユーザーが**閲覧だけ**できる（器具詳細のユーザー一覧 → `/users/:id`）。メールアドレスはどのAPIでも返さない。
- ランキングは作らない。ユーザー一覧を習得率の順に並べることもしない（登録が古い順）。
- 器具データは、開発者が書いたCSVをコマンドで取り込む。`code` が同じ器具は更新、なければ追加する。再取り込みしても既存の習得状況は残し、CSVから消した器具もデータベースからは削除しない。
- 器具の写真は、公開・改変が認められたフリー素材だけを使い、出典・作者・ライセンスを器具詳細に表示する。見つからない器具は仮画像。メーカーのカタログなど利用が認められていない画像や、職場の情報は使わない。

## 作業の進め方

- 計画・説明・質問の選択肢・報告はすべて日本語で書く。
- 要件定義書の「13-2. 未決定」「13-3. 提案（未承認）」にある事項や、要件に書かれていない仕様は、勝手に確定しない。提案として示し、確認してから進める。
- 開発対象外（要件定義書11章）の機能は作らない。
- 成果物や実装ステップを1つ終えるごとに止まり、ユーザーの確認を得てから次に進む。指示があるまで次の段階（特に実装）を始めない。
- コミットはユーザーに確認してから行う。
- 実装は**機能ごと**に、バックエンド → フロントエンドの順で行う（順番は設計書15章）。1つの機能は1つのブランチ・1つのプルリクエストにまとめ、バックエンドとフロントエンドがそれぞれ終わったところで止まって確認を得る。
- 画面はプロトタイプに合わせて作る。プロトタイプと違う見た目・動きにしたいときや、プロトタイプにない部分（読み込み中・通信エラーの表示など）は、勝手に決めずに提案して確認する。

## ブランチの運用

- `main` に直接コミットしない。作業は必ず `main` から作った作業ブランチで行う。
- ブランチ名は `種類/内容` の形にする：`feature/〇〇`（新しい機能）、`fix/〇〇`（不具合の修正）、`docs/〇〇`（文書の変更）。内容は英小文字とハイフンで書く（例：`feature/instrument-list`）。
- 作業が終わったら GitHub でプルリクエストを作り、ユーザーが確認してから `main` にマージする。マージはユーザーが行う。
