# 設計書：手術器具学習アプリ（instrument-learning）

| 項目 | 内容 |
|---|---|
| 版 | 2.2 |
| 最終更新日 | 2026-12-09 |
| 状態 | 承認済み（2026-11-29） |
| 元にした文書 | [要件定義書](requirements.md)（版1.10）、[プロトタイプ](../prototype/index.html) |

この設計書は、要件定義書の内容を「どう作るか」に落とし込んだもの。設計上の判断のうち、レビューで決まったものは 14章にまとめている。

---

## 1. システム構成

```mermaid
flowchart LR
  subgraph ブラウザ
    SPA[React + TypeScript<br>画面]
  end
  subgraph サーバー（1つのサービス・1つのドメイン）
    Rails[Ruby on Rails<br>APIモード]
    Static[ビルド済みの画面ファイル]
  end
  DB[(PostgreSQL)]
  Storage[(画像の保存先<br>本番は S3)]

  SPA -- "/ （画面の読み込み）" --> Static
  SPA -- "/api/...（JSON・Cookie）" --> Rails
  Rails --> DB
  Rails --> Storage
```

- 画面（React）は、ビルドしたファイルを Rails から配信する。画面と API が同じドメインになるため、ログイン用の Cookie が安定して使える（要件9章）。
- 画像（器具の写真・プロフィール画像）は、Rails の Active Storage を使って保存する。開発時はローカルのディスク、本番は AWS の S3 に保存する。
- 本番は AWS で動かす。サーバーの部分（Rails と画面のファイル）は、1つの Docker イメージにして ECS Fargate で動かす（13章）。

## 2. 技術スタック

要件定義書9章の内容を、使うライブラリまで含めて詳しくしたもの。

| 分類 | 使うもの | 用途 |
|---|---|---|
| 画面 | React 19、TypeScript、Vite | 画面の作成、ビルド |
| 画面 | React Router | 画面の切り替え（URLの管理） |
| 画面 | TanStack Query | APIからのデータ取得と、画面のデータの再取得 |
| 画面 | Tailwind CSS | 見た目の作成（プロトタイプの見た目を再現する） |
| サーバー | Ruby 3.4、Rails 8（APIモード） | API |
| サーバー | Rails 8 標準の認証機能、bcrypt | ログイン、パスワードの暗号化 |
| サーバー | Active Storage、image_processing（libvips） | 画像の保存、プロフィール画像の切り抜き・縮小 |
| データベース | PostgreSQL 17 | データの保存 |
| テスト | RSpec、factory_bot | サーバー側のテスト |
| テスト | Vitest、Testing Library | 画面側のテスト |
| 品質 | RuboCop、ESLint、Brakeman | コードの書き方の確認、セキュリティの確認 |
| 自動化 | GitHub Actions | テストの自動実行 |
| 開発環境 | Docker、docker compose | 開発環境の起動 |

## 3. ディレクトリ構成

画面とサーバーを1つのリポジトリで管理する（モノレポ）。

```
instrument-learning/
├── backend/                 Rails（APIモード）
│   ├── app/
│   │   ├── controllers/api/ API
│   │   ├── models/
│   │   └── queries/         一覧の絞り込み・集計の処理
│   ├── db/
│   │   ├── migrate/
│   │   └── seeds/           器具のCSV・画像、サンプルユーザー
│   ├── lib/tasks/           器具の取り込みコマンド
│   └── spec/                RSpec
├── frontend/                React + TypeScript
│   └── src/
│       ├── pages/           画面ごとの部品
│       ├── components/      共通の部品
│       ├── api/             APIの呼び出し
│       └── features/        絞り込み・編集モードなどの処理
├── docs/                    要件定義書・設計書
├── infra/                   AWS の構成（Terraform）。手順は infra/README.md
├── prototype/               プロトタイプ
├── docker-compose.yml       開発環境
├── Dockerfile               本番用（画面のビルド → Railsに配置）
└── .github/workflows/       GitHub Actions
```

## 4. データベース設計

### 4-1. ER図

```mermaid
erDiagram
  users ||--o{ sessions : "ログイン中の端末"
  users ||--o{ instrument_learnings : "習得した器具"
  instruments ||--o{ instrument_learnings : ""
  instruments ||--o{ instrument_departments : ""
  departments ||--o{ instrument_departments : ""

  users {
    bigint id PK
    string email "一意"
    string password_digest
    string nickname "1〜20文字"
    string kind "regular / sample / demo"
    datetime created_at
  }
  sessions {
    bigint id PK
    bigint user_id FK
    string ip_address
    string user_agent
    datetime created_at
  }
  departments {
    bigint id PK
    string name "一意"
    integer position "表示順"
  }
  instruments {
    bigint id PK
    string code "一意・CSVで使う変わらないキー"
    string name
    string image_source_url "写真の出典"
    string image_author "写真の作者"
    string image_license "写真のライセンス"
  }
  instrument_departments {
    bigint id PK
    bigint instrument_id FK
    bigint department_id FK
  }
  instrument_learnings {
    bigint id PK
    bigint user_id FK
    bigint instrument_id FK
    datetime created_at "習得した日時"
  }
```

画像は Active Storage の標準のテーブル（`active_storage_blobs` など）で管理し、次のように紐づける。

- `instruments` の `image`（器具の写真、1枚）
- `users` の `avatar`（プロフィール画像、1枚、任意）

### 4-2. テーブルの説明

| テーブル | 説明 | 主な制約 |
|---|---|---|
| `users` | ユーザー | `email` は大文字・小文字を区別せず一意。`nickname` は1〜20文字。`kind` は通常のユーザー（`regular`）、デモ用のサンプルユーザー（`sample`）、「デモで試す」で作られるユーザー（`demo`）のいずれか |
| `sessions` | ログイン状態（Rails 8 標準の認証機能） | ユーザーを削除すると一緒に削除 |
| `departments` | 診療科 | `name` は一意。`position` の小さい順に表示する（要件4-2） |
| `instruments` | 器具 | `code` は一意。写真のクレジットを持つ（要件8-1） |
| `instrument_departments` | 器具と診療科の紐づけ（多対多、要件7章） | `(instrument_id, department_id)` の組で一意 |
| `instrument_learnings` | 習得状況 | `(user_id, instrument_id)` の組で一意 |

### 4-3. 習得状況の持ち方

- **行がある＝習得済み、行がない＝未習得** とする。
- このため、新しく器具を追加しても、全ユーザーで自動的に「未習得」になる（要件8-4）。既存の行には触れないので、これまでの習得状況はそのまま残る。
- 習得率は、表示のたびに器具の数と行の数から計算する（数を保存しない）。器具が増えても、自動的に新しい数で計算される（要件8-4）。
- 器具の用途・説明などは、将来 `instruments` に列を追加すれば対応できる（要件8-4）。

### 4-4. インデックス

| テーブル | インデックス | 目的 |
|---|---|---|
| `users` | `lower(email)` に一意インデックス | ログイン時の検索、重複の防止 |
| `instruments` | `code` に一意インデックス | CSVの取り込み |
| `instrument_departments` | `(instrument_id, department_id)` に一意、`department_id` | 診療科での絞り込み |
| `instrument_learnings` | `(user_id, instrument_id)` に一意、`instrument_id` | 自分の習得状況の取得、みんなの習得人数の集計 |

## 5. API設計

### 5-1. 共通のルール

- すべて `/api` から始まり、JSON でやりとりする（プロフィール画像の送信だけは `multipart/form-data`）。
- ログイン状態は Cookie で管理する。ログインが必要な API を、ログインせずに呼ぶと `401` を返す。
- エラーは次の形で返す。

```json
{ "errors": { "nickname": ["は20文字以内で入力してください"] } }
```

| ステータス | 意味 |
|---|---|
| `200` / `201` / `204` | 成功 |
| `401` | ログインしていない、またはメールアドレスかパスワードが違う |
| `403` | CSRF トークンがない、または違う（10章） |
| `404` | 器具が見つからない |
| `422` | 入力内容に誤りがある |
| `429` | ログインの試行回数が多すぎる |

### 5-2. API一覧

| メソッド | パス | ログイン | 内容 |
|---|---|---|---|
| POST | `/api/registration` | 不要 | アカウント登録（`email`、`password`、`nickname`）。登録後はログイン状態になる |
| POST | `/api/session` | 不要 | ログイン（`email`、`password`） |
| DELETE | `/api/session` | 必要 | ログアウト |
| POST | `/api/demo_session` | 不要 | 「デモで試す」。デモ用のユーザーを作ってログインする（6-3） |
| GET | `/api/me` | 必要 | 自分の情報（ニックネーム、プロフィール画像のURL） |
| PATCH | `/api/me` | 必要 | プロフィールの変更（`nickname`、`avatar`、`remove_avatar`） |
| GET | `/api/progress` | 必要 | 全体の進捗と、診療科ごとの進捗 |
| GET | `/api/departments` | 必要 | 診療科の一覧（絞り込み用） |
| GET | `/api/instruments` | 必要 | 器具一覧（検索・絞り込み） |
| GET | `/api/instruments/:id` | 必要 | 器具詳細（みんなの習得状況と、習得済み・未習得のユーザー一覧を含む） |
| GET | `/api/users/:id` | 必要 | 他のユーザーのホーム画面（プロフィール、進捗） |
| GET | `/api/users/:id/learned_instruments` | 必要 | 他のユーザーの習得済みの器具（30件ずつ） |
| PUT | `/api/instruments/:id/learning` | 必要 | 自分を「習得済み」にする |
| DELETE | `/api/instruments/:id/learning` | 必要 | 自分を「未習得」に戻す |
| PATCH | `/api/learnings` | 必要 | 習得状況の一括変更（編集モードの保存） |

### 5-3. 主なAPIの詳細

**GET `/api/progress`**

```json
{
  "overall": { "total": 26, "learned": 8, "rate": 31 },
  "departments": [
    { "id": 1, "name": "整形外科", "total": 12, "learned": 3, "rate": 25 }
  ]
}
```

- `rate` は `learned ÷ total × 100` を四捨五入した整数。`total` が0のときは0。
- 共通器具は、全体の数では1つとして数える（要件7章）。

**GET `/api/instruments?q=ペア&status=unlearned&department_ids[]=1&department_ids[]=2`**

| パラメーター | 内容 |
|---|---|
| `q` | 器具名の部分一致（省略可） |
| `status` | `all`（初期値）／`learned`／`unlearned` |
| `department_ids[]` | 診療科のID。複数指定すると「いずれかに所属する」器具（省略すると全診療科） |
| `after` | 無限スクロールの続き。前回の `next_cursor` を渡すと、その後の30件を返す（省略すると最初から） |

```json
{
  "instruments": [
    {
      "id": 1, "name": "ペアン鉗子",
      "image_url": "...",
      "departments": [{ "id": 2, "name": "消化器外科" }],
      "learned": false
    }
  ],
  "total": 45,
  "next_cursor": 30
}
```

- 1回に返すのは30件（要件5-1）。`total` は条件に合う器具の全体の数、`next_cursor` は続きがあれば最後の器具のID、なければ `null`。
- 並び順がID順なので、「このIDより後」で続きを取る。途中で器具が追加されても、重複や抜けが起きにくい。
- おかしな値（知らない `status`、数字でない `department_ids[]`）はエラーにせず無視する。
- `image_url` は写真がなければ `null`。画面で仮画像を表示する。カードの診療科は表示順に並べる。

- 3つの条件はすべて AND で組み合わせる（要件5-6）。
- 共通器具が重複しないように、器具のIDで重複を除く（要件5-2、5-5）。
- 並び順は器具のID順（CSVに書いた順）。

**GET `/api/instruments/:id`**

```json
{
  "id": 1, "name": "ペアン鉗子",
  "image_url": "...",
  "image_credit": { "author": "...", "license": "CC BY 4.0", "source_url": "https://..." },
  "departments": [{ "id": 2, "name": "消化器外科" }],
  "learned": true,
  "everyone": {
    "users": 10, "learned": 9, "rate": 90,
    "learned_users": [{ "id": 3, "nickname": "さとう", "avatar_url": null, "me": false }],
    "unlearned_users": [{ "id": 8, "nickname": "すずき", "avatar_url": "...", "me": false }],
    "more_learned": 0, "more_unlearned": 0
  }
}
```

- `everyone` は、みんなの習得状況（要件6-2）。数える対象・一覧に出す対象は 6-3 のとおり。
- ユーザー一覧は登録が古い順。それぞれ最初の20人だけを返し、残りの人数を `more_learned`／`more_unlearned` で返す（要件6-2）。全員分は `?all_users=true` で取得する。
- 返すのはニックネームとプロフィール画像だけで、メールアドレスは返さない。
- 存在しない器具は `404`。

**PATCH `/api/me`**（`multipart/form-data`）

| パラメーター | 内容 |
|---|---|
| `nickname` | 新しいニックネーム（1〜20文字） |
| `avatar` | 新しいプロフィール画像（JPEG／PNG／WebP、5MBまで） |
| `remove_avatar` | `true` で今の画像を削除する |

- どれも省略できる。成功したら GET `/api/me` と同じ形（`avatar_url` に画像の URL）を返す。
- 誤りがあれば、何も変えずに `422`（例：`{"errors":{"avatar":["は JPEG／PNG／WebP の画像を選んでください"]}}`）。ニックネームと画像の両方に誤りがあれば、両方を返す。
- 変えられるのはログイン中の自分だけ。リクエストに `user_id` があっても使わない。

**PUT／DELETE `/api/instruments/:id/learning`**

- PUT で自分を「習得済み」、DELETE で「未習得」にし、どちらも `204` を返す。
- すでにその状態でもエラーにしない（何度送っても同じ結果）。同時に2回送られても、DB の一意の制約で1行だけになる。
- 常にログイン中のユーザーの分だけを変える。リクエストに `user_id` があっても使わない。

**GET `/api/users/:id`**

```json
{
  "id": 8, "nickname": "すずき", "avatar_url": "...", "me": false,
  "progress": {
    "overall": { "total": 26, "learned": 11, "rate": 42 },
    "departments": [{ "id": 1, "name": "整形外科", "total": 12, "learned": 4, "rate": 33 }]
  },
}
```

- 閲覧専用。このユーザーの情報や習得状況を変更する API はない。
- 自分以外のデモ用ユーザー（`kind = demo`）と、存在しないユーザーを指定した場合は `404` を返す。
- 自分を指定すると `me: true`（画面は自分のホームへ移動する）。

**GET `/api/users/:id/learned_instruments?after=30`**

- そのユーザーの習得済みの器具を、器具一覧（`/api/instruments`）と同じ形で30件ずつ返す（`instruments`・`total`・`next_cursor`）。要件4-5。
- 無限スクロールにしたため、`/api/users/:id` から分けた（2026-12-06）。カードの `learned` は、見ている自分の習得状況。
- 見られないユーザーは、`/api/users/:id` と同じく `404`。

**PATCH `/api/learnings`**

```json
{ "changes": [{ "instrument_id": 3, "learned": true }, { "instrument_id": 5, "learned": false }] }
```

- 1つのトランザクションで実行し、途中で失敗したらすべて取り消す。成功したら `204`。
- 次の場合は、何も変更せずに `422` を返す（`{"errors":{"changes":["..."]}}`）。
  - 存在しない器具のIDが含まれている
  - 同じ器具が2回含まれている
  - `learned` が true／false ではない、変更が空
  - 1,000件を超える（念のための上限。2026-12-05決定）
- 常にログイン中のユーザーの分だけを変える。リクエストに `user_id` があっても使わない。

## 6. 認証・権限

### 6-1. ログイン

- Rails 8 標準の認証機能（`has_secure_password` とセッション）を使う。
- Cookie の設定：`HttpOnly`（JavaScriptから読めない）、`Secure`（HTTPSのみ）、`SameSite=Lax`。署名を付けて改ざんを防ぐ。
- ログイン状態は**ログインしてから2週間**保つ（要件3-1）。Cookie の期限を2週間にし、サーバー側でも2週間たったセッションは無効にして削除する。
- パスワードの条件は **8文字以上・72文字以下**（72文字は bcrypt の上限）。
- ログインは、同じ IP アドレスから3分間に10回までに制限する（Rails 8 の `rate_limit`）。
- 本番（AWS）では通信が CloudFront → ALB を通るため、`request.remote_ip` は CloudFront の住所になる。そのため、回数制限とログイン記録の IP アドレスは `ClientIp`（`backend/app/services/client_ip.rb`）で決める。環境変数 `TRUST_CLOUDFRONT_VIEWER_ADDRESS=1` があるときだけ、CloudFront が付ける `CloudFront-Viewer-Address` ヘッダーから本当の通信元を読む（ALB は CloudFront からの通信しか受け付けないので、偽のヘッダーは届かない）。それ以外は `request.remote_ip` を使う。

### 6-2. 操作の制限（要件8-3）

| 対策 | 内容 |
|---|---|
| APIを作らない | 器具・診療科の登録・変更・削除の API は作らない |
| 自分の分だけ | 習得状況の API は、常にログイン中のユーザー（`Current.user`）の分だけを読み書きする。リクエストで `user_id` を受け付けない |
| 他人の情報は閲覧だけ | 他のユーザーのニックネーム・画像・進捗・習得済みの器具は閲覧できる（要件4-5、6-2）。変更する API はない |
| 返さない情報 | どの API も、他人のメールアドレスは返さない |
| テストで確認 | 「ログインしていないと呼べない」「他人の習得状況は変わらない」「他人のメールアドレスが返らない」ことを RSpec で確認する |

### 6-3. 「デモで試す」の仕組み

採用担当者が同時に試しても、お互いの操作が混ざらないようにする案。

- 「デモで試す」を押すたびに、`kind = demo` のユーザーを新しく作ってログインする。
  - ニックネームは「デモユーザー」。最初から数件の器具を習得済みにしておく（要件3-4）。
- デモ用のユーザーは、作ってから24時間たったら自動で削除する。常に動く裏方の処理（ジョブの実行用のワーカー）は増やさず、次の3つで行う（2026-12-06決定）。
  1. 誰かが「デモで試す」を押したときに、24時間を過ぎたデモ用ユーザーをまとめて削除する
  2. デモ用ユーザー本人が24時間を過ぎてから使おうとしたら、その場で削除して `401` を返す（画面はログイン画面へ）
  3. 手動でも消せるコマンド `bin/rails demo_users:cleanup`
  - 削除するときは、習得状況・ログイン状態・プロフィール画像も一緒に消す
- デモ用ユーザーのメールアドレスとパスワードはランダム。ログアウトしたら、同じデモ用ユーザーには戻れない。
- 「デモで試す」は、ログインと同じく同じ IP アドレスから3分間に10回まで（超えたら `429`）。本番の IP アドレスの決め方は 6-1 と同じ。
- みんなの習得人数で数える対象と、ユーザー一覧・他のユーザーのホーム画面に出す対象（要件6-2、4-5）：
  - 数える：通常のユーザー（`regular`）、サンプルユーザー（`sample`、9人）、**自分自身**（デモ用ユーザーとして入っている場合も含む）
  - 数えない：自分以外のデモ用ユーザー（`demo`）。採用担当者が試すたびに人数が増えていくのを防ぐため

## 7. 画面設計

### 7-1. 画面一覧

| 画面 | URL | ログイン |
|---|---|---|
| ログイン | `/login` | 不要 |
| アカウント登録 | `/signup` | 不要 |
| ホーム | `/` | 必要 |
| プロフィール編集 | `/profile` | 必要 |
| 器具一覧 | `/instruments` | 必要 |
| 器具詳細 | `/instruments/:id` | 必要 |
| 他のユーザーのホーム | `/users/:id` | 必要 |

- ログインしていない状態でログインが必要な画面を開くと、ログイン画面に移動する。
- 器具一覧の絞り込み条件は URL に入れる（例：`/instruments?status=unlearned&dept=1,2&q=ペア`）。これにより、ホームの診療科から条件つきで一覧を開けて（要件4-2）、詳細から戻ったときも条件が残る。

### 7-2. 画面遷移

```mermaid
flowchart TD
  Login[ログイン] -- ログイン／デモで試す --> Home[ホーム]
  Login -- アカウント登録へ --> Signup[アカウント登録]
  Signup -- 登録 --> Home
  Home -- プロフィール --> Profile[プロフィール編集]
  Profile -- 保存／戻る --> Home
  Profile -- ログアウト --> Login
  Home -- 診療科を選ぶ --> List[器具一覧<br>診療科の条件つき]
  Home -- すべての器具を見る --> List
  List -- 器具を選ぶ --> Detail[器具詳細]
  Detail -- 戻る --> List
  Detail -- 診療科のタグ --> List
  Detail -- ユーザーを選ぶ --> UserHome[他のユーザーのホーム<br>閲覧専用]
  UserHome -- 習得済みの器具を選ぶ --> Detail
  List -. 右上のアイコン .-> Home
  Detail -. 右上のアイコン .-> Home
  Profile -. 右上のアイコン .-> Home
  UserHome -. 右上のアイコン .-> Home
```

### 7-3. 画面ごとの動き

プロトタイプの画面を正とする。主な動きは次のとおり。

| 画面 | 主な動き |
|---|---|
| 共通 | ログイン後は、ヘッダー右上に自分のアイコン（タップでホームへ）。最初にログイン状態を確かめている間は「読み込み中…」、サーバーにつながらないときは「通信に失敗しました。時間をおいてお試しください」と表示する |
| ホーム | プロフィール（タップで編集へ）、全体の進捗、診療科ごとの進捗（タップで一覧へ）、すべての器具へのボタン |
| プロフィール編集 | ニックネーム、プロフィール画像の選択・削除、保存、一番下にログアウト（確認あり） |
| 器具一覧 | 検索（日本語の変換が確定してから絞り込む）、習得状況の切り替え、診療科の絞り込み（下から出るシート）、編集モード。「条件をクリア」は絞り込みの行の右端、「編集」は件数の行の右端に置く（プロトタイプから変更。14章 No.23） |
| 編集モード | カードをタップで切り替え、画面下部に「保存」「キャンセル」。変更があるときだけ、キャンセル時・画面を離れる時に「変更を破棄しますか？」 |
| 器具詳細 | 写真とクレジット、自分の習得状況（スイッチで即保存）、習得の目安、みんなの習得状況（人数、習得済み・未習得のユーザー一覧。タップでその人のホームへ） |
| 他のユーザーのホーム | プロフィール、全体の進捗、診療科ごとの進捗（タップしても移動しない）、習得済みの器具の一覧（タップで器具詳細へ）。編集・ログアウトはなし |

### 7-4. データの取得と更新（画面側）

- APIの結果は TanStack Query で保持する。
- 習得状況を変えたら、関係するデータ（進捗・一覧・詳細）を取り直して、画面の数字を最新にする。
- 編集モードの変更内容は、保存するまで画面の中だけで持ち、API には送らない。
- 編集モードで保存していない変更があるとき、ほかの画面への移動（戻るボタン・アイコン・ブラウザの戻る）は React Router の `useBlocker` で止めて「変更を破棄しますか？」と確認する。一覧の中で絞り込み条件を変えるのは止めない。再読み込み・タブを閉じるときは、ブラウザの確認（`beforeunload`）を出す。このため、画面の切り替えは `createBrowserRouter` で定義する。

## 8. 画像の扱い

### 8-1. 器具の写真

- フリー素材を使い、器具ごとに出典・作者・ライセンスを記録する（要件8-2）。
- 器具詳細画面の写真の下に「画像：作者名／ライセンス／出典へのリンク」を表示する。
- フリー素材が見つからない器具は、仮画像を使う。

### 8-2. プロフィール画像

- 受け付ける形式は JPEG／PNG／WebP、大きさは5MBまで（要件3-3）。サーバー側でも確認する。
- 保存時に、中央を正方形に切り抜き、256×256ピクセルに縮小する（libvips を使用）。
- 形式は、ファイル名や送られてきた種類ではなく、**ファイルの中身**で判定する。
- 作り直した画像は **WebP** で保存する（透明な部分のある PNG もきれいに保てるため）。撮影場所などの付加情報（メタデータ）も消える。作り直した画像だけを保存し、元のファイルは保存しない。
- 画像を変えたり削除したりしたら、古い画像はすぐに削除する。
- プロフィール画像は、ログインしている全ユーザーに公開する（要件3-3）。
- 不適切な画像への対策（通報など）は今回は作らない（要件11章の将来候補）。

## 9. 器具データの取り込み

### 9-1. CSVの形式

`backend/db/seeds/instruments.csv`

```csv
code,name,departments,image,image_author,image_license,image_source_url
pean,ペアン鉗子,消化器外科;泌尿器科;その他,pean.jpg,作者名,CC BY 4.0,https://...
kocher,コッヘル鉗子,整形外科;消化器外科,kocher.jpg,作者名,CC0,https://...
```

- 1行に1つの器具。複数の診療科は `;` で区切る。
- `image` は `backend/db/seeds/images/` に置いたファイル名。
- 診療科の表示順は `backend/db/seeds/departments.csv`（`name,position`）で決める。

### 9-2. 取り込みコマンド

```bash
docker compose run --rm backend bin/rails instruments:import
```

- `code` が同じ器具があれば更新し、なければ追加する。
- 器具と診療科の紐づけは、CSVの内容に合わせて作り直す。
- 習得状況（`instrument_learnings`）には触れないので、既存ユーザーの習得状況は残る（要件8-2）。
- CSVから消した器具は、データベースからは削除しない（習得状況を消さないため）。
- 何度実行しても同じ結果になるように作る。

## 10. セキュリティ

| 項目 | 対策 |
|---|---|
| パスワード | bcrypt で暗号化して保存する |
| ログインの総当たり | ログインの回数制限（6-1） |
| CSRF（なりすましの送信） | `SameSite=Lax` の Cookie に加え、Rails の CSRF トークンを確認する。サーバーは毎回のレスポンスで `CSRF-TOKEN` Cookie（JavaScript から読める）にトークンを入れ、画面はその値を `X-CSRF-Token` ヘッダーで送る。トークンがない・違う場合は `403`。ログイン・ログアウトの前後でトークンを作り直す |
| 他人のデータの操作 | 6-2 のとおり、API は常にログイン中のユーザーの分だけを扱う |
| 画像のアップロード | 形式と大きさをサーバー側で確認する。保存時に画像を作り直す（切り抜き・縮小）ので、元のファイルをそのまま配信しない |
| 通信 | 本番は HTTPS のみ。HTTPS は CloudFront が受け持ち、http で来たら https に案内する。Rails は `assume_ssl`・`force_ssl` で HTTPS として扱い、Cookie は `Secure` |
| 本番の入口 | 入口は CloudFront だけ。ALB はファイアウォールで CloudFront 以外を通さず、さらに CloudFront だけが知っている合言葉（`X-Origin-Verify` ヘッダー）がない通信を `403` にする。ECS は ALB からだけ、RDS は ECS からだけ受け付ける（RDS はインターネットにつながらない） |
| 入ってよいホスト名 | `APP_HOSTS`（CloudFront の住所）以外のホスト名でのアクセスを断る。ALB の確認用の `/up` だけは除く |
| 秘密の情報 | パスワードや鍵は環境変数で渡し、リポジトリに入れない。本番では Terraform がランダムに作り、SSM パラメータストアに暗号化して保管して、ECS の起動時に渡す |
| 権限 | ECS の IAM ロールは、このアプリの ECR・ログ・SSM の値・画像用 S3 だけを使える |
| 画像の保存先 | S3 は公開禁止・暗号化・HTTPS 限定。画像は Rails が作る期限付き（5分）の署名付き URL でだけ見られる |
| ライブラリの脆弱性 | Brakeman、bundler-audit、npm audit を CI で実行する。本番用の箱は、作るときに OS の部品を最新にし（`apt-get upgrade`）、ECR に入れたときに自動で検査する |

## 11. テスト方針

| 種類 | 道具 | 主に確認すること |
|---|---|---|
| モデル | RSpec | 入力のチェック（ニックネーム1〜20文字など）、一意の制約 |
| API | RSpec（リクエストスペック） | 各 API の結果、ログインしていない場合の `401`、他人の習得状況が変わらないこと |
| 集計・絞り込み | RSpec | 共通器具を二重に数えない、条件の組み合わせ、重複なし、みんなの人数の数え方 |
| 取り込み | RSpec | 再実行しても習得状況が残る、新しい器具は未習得になる |
| 画面 | Vitest、Testing Library | 絞り込みの条件と URL の対応、編集モード（変更件数、破棄の確認）、検索の変換中の扱い |

GitHub Actions（`.github/workflows/ci.yml`）で、`main` へのプルリクエストと `main` への push のたびに、次の4つのジョブを同時に自動で実行する。

| ジョブ | 準備 | 実行すること |
|---|---|---|
| backend | Ruby（`backend/.ruby-version`）、PostgreSQL 17（サービス）、libvips | RuboCop → Brakeman（警告があれば失敗）→ bundler-audit（`--update`）→ テスト用 DB の作成 → RSpec |
| frontend | Node 22、`npm ci` | ESLint → 型チェック → Vitest → ビルド → npm audit |
| docker | Docker（作る途中の状態は GitHub に保存して2回目から速くする）、PostgreSQL 17（サービス） | 本番用の箱（ルートの `Dockerfile`）を作る → 起動する（DB の準備・器具の取り込み・サンプルユーザーの作成）→ `/up`・画面の URL・`/api/me`・`/api/unknown` の応答と、器具26種類・サンプルユーザー9人を確かめる |
| terraform | Terraform 1.16 | `terraform fmt -check`（書き方）→ `terraform init -backend=false` → `terraform validate`（書き間違い）。AWS にはつながない |

- npm audit は、公開する画面に入るライブラリだけを対象にし、重大なもの（high 以上）で失敗にする（`npm audit --omit=dev --audit-level=high`）。開発中だけ使う道具の弱点では止めない。
- **4つのジョブ（backend・frontend・docker・terraform）がすべて成功（✅）しないと `main` にマージできない**（GitHub のブランチの設定で「必須のチェック」にする）。docker は AWS での公開の準備（2026-12-07）で、terraform は AWS の構成を書いたとき（2026-12-08）に追加した。
- 同じブランチに続けて push したら、前の実行を止める。CI に与える権限はリポジトリを読むだけ。
- 手元でも、バックエンドは `bin/ci`（`backend/config/ci.rb`）で、RuboCop・bundler-audit・Brakeman・RSpec をまとめて実行できる。

## 12. 開発環境

- `docker compose up` で、PostgreSQL と Rails を起動する。
- 画面（Vite）の開発サーバーも docker compose で起動し、`/api` へのアクセスを Rails に転送する（画面と API を同じドメインとして扱うため）。
- 初回のセットアップ：DB の作成 → マイグレーション → 器具の取り込み → サンプルユーザーの作成（`bin/rails db:seed`）。

## 13. 本番環境

AWS（東京リージョン）で公開する（2026-12-06 決定）。構成は Terraform のコード（`infra/`）で管理し、作り方・新しい版の出し方・片付けの手順は [infra/README.md](../infra/README.md) に書く。

```mermaid
flowchart LR
  User[ブラウザ] -- HTTPS --> CF[CloudFront]
  CF -- "HTTP＋合言葉ヘッダー" --> ALB[ALB]
  ALB --> ECS[ECS Fargate<br>Rails＋画面 1つ]
  ECS --> RDS[(RDS PostgreSQL 17<br>非公開用サブネット)]
  ECS --> S3[(S3<br>プロフィール画像)]
  ECS -. 起動時 .-> SSM[SSM<br>秘密の値]
```

| 部分 | 使うもの | 主な設定 |
|---|---|---|
| 入口 | CloudFront | 標準の証明書（`*.cloudfront.net`。独自ドメインなし）、キャッシュなし、ブラウザからの情報（Cookie・ホスト名など）と本当の通信元を ALB に渡す |
| 受付 | ALB | 80番。合言葉のヘッダーがない通信は `403`。`/up` で箱が元気かを確かめる |
| アプリ | ECS Fargate | 0.25 vCPU・0.5GB の箱を1つ。新しい箱が元気になってから古い箱を止める。失敗したら元の版に戻す |
| データベース | RDS PostgreSQL 17 | db.t4g.micro、1か所、暗号化、自動バックアップ1日。`sslmode=require` でつなぐ |
| 画像 | S3 | 公開禁止。名前の後ろはランダムな8文字（AWS のアカウント番号は使わない） |
| 本番用の箱 | ECR | 名札は Git のコミット番号（上書き禁止）。名札付きの箱を5つまで残す。入れたときに弱点を検査 |
| 秘密の値 | SSM パラメータストア | `SECRET_KEY_BASE`・`DATABASE_URL` |
| ログ | CloudWatch Logs | 7日で消す |
| 料金 | AWS Budgets | 月 $60 の予算。クレジットを引く前の金額で数え、超えそうならメール |

- `Dockerfile` で、画面をビルドしてから Rails に組み込み、1つのイメージにする。`index.html` は `public/` ではなく `spa/` に置き、`FrontendController` が返す（`public/` のファイルは1年間キャッシュされるため）。
- 箱が起動すると `bin/docker-entrypoint` が、DB の準備（`db:prepare`）→ 器具の取り込み → サンプルユーザーの作成をしてから Rails を立ち上げる。どれも何度実行してもよい。
- 環境変数：`DATABASE_URL`・`SECRET_KEY_BASE`（SSM から）、`APP_HOSTS`（CloudFront の住所）、`AWS_S3_BUCKET`・`AWS_REGION`（画像の保存先。権限は IAM ロールで渡すので、鍵は使わない）、`RAILS_LOG_LEVEL`、`TRUST_CLOUDFRONT_VIEWER_ADDRESS=1`（6-1）。
- 手元で本番用の箱を `http://localhost` で試すときだけ、`LOCAL_HTTP=1`・`ACTIVE_STORAGE_SERVICE=local` を渡す（AWS では渡さない）。
- 料金の目安は月 約 $54〜59。無料クレジットの範囲で動かし、評価が終わったら `terraform destroy` で消す（最後の DB のバックアップは取らない）。

## 14. 設計上の決定事項（2026-11-28）

| No. | 事項 | 決定内容 | 記載箇所 |
|---|---|---|---|
| 1 | 見た目の作り方 | Tailwind CSS を使う | 2 |
| 2 | パスワードの条件 | 8文字以上・72文字以下 | 6-1 |
| 3 | 「デモで試す」の仕組み | 押すたびにデモ用ユーザーを作り、24時間で削除。自分以外のデモ用ユーザーはみんなの人数に数えない。ユーザー一覧・他のユーザーのホーム画面にも出さない | 6-3 |
| 4 | 器具一覧の並び順 | 器具のID順（CSVに書いた順） | 5-3 |
| 5 | CSVから消した器具 | データベースからは削除しない | 9-2 |
| 6 | サンプルユーザーの人数 | 9人（自分を含めて10人で数える状態から始まる） | 6-3 |
| 7 | アプリの名前 | instrument-learning | ― |
| 8 | ログイン状態を保つ期間（2026-11-30） | ログインしてから2週間 | 6-1 |
| 9 | CSRF トークンの渡し方（2026-11-30） | `CSRF-TOKEN` Cookie で渡し、`X-CSRF-Token` ヘッダーで受け取る。違えば `403` | 5-1、10 |
| 10 | 開発中の器具データ（2026-12-03） | 本番のデータが決まるまで、プロトタイプと同じ26器具・5診療科を仮の CSV として使う（写真なし） | 9 |
| 11 | 器具一覧ができるまでのホーム（2026-12-03） | 診療科の行と「すべての器具を見る」は、段階4（器具一覧）までは押せない状態にしていた。**段階4で解消**し、一覧へのリンクにした | 15 |
| 12 | 器具一覧の表示方法（2026-12-03） | 無限スクロール。30件ずつ読み込む | 5-3 |
| 13 | 詳細・編集ができるまでの一覧（2026-12-03） | 器具カードを押して詳細に移動する動き（段階5）と「編集」ボタン（段階6）は、それぞれの段階まで押せない状態で表示する。**詳細は段階5、編集は段階6で解消** | 15 |
| 14 | 仮画像の色（2026-12-03） | 診療科名をコードに書かないため、最初の診療科のIDで色の一覧の何番目かを決める。仮データではプロトタイプと同じ色になる | 8-1 |
| 15 | みんなの習得状況ができるまでの詳細（2026-12-04） | 器具詳細の「みんなの習得状況」は、段階7までは見出しとカードだけ置き「準備中です」と表示する | 15 |
| 16 | 習得状況の保存に失敗したとき（2026-12-04） | 詳細のスイッチを元に戻し、画面下に「保存できませんでした。時間をおいてお試しください」と表示する | 7-3 |
| 17 | 編集モードの保存に失敗したとき（2026-12-05） | 編集モードと変更はそのまま残し、画面下に「保存できませんでした。時間をおいてお試しください」と表示する。もう一度保存できる | 7-3 |
| 18 | まとめて変更できる件数（2026-12-05） | 1回の保存で1,000件まで。超えたら `422` | 5-3 |
| 19 | サンプルユーザーを入れる時期（2026-12-06） | 段階9から段階7に前倒し。プロトタイプと同じ9人と習得状況を `bin/rails db:seed` で入れる（メールは `sampleN@example.invalid`、パスワードはランダムでログインできない） | 6-3、15 |
| 20 | 他のユーザーの習得済みの器具（2026-12-06） | 器具一覧と同じ無限スクロール（30件ずつ）。API を `/api/users/:id/learned_instruments` に分けた | 5-3 |
| 21 | プロフィール編集の説明文（2026-12-06） | プロトタイプの「あなたにだけ表示されます」は、全員に公開する今の仕様と合わないため、実装では「ニックネームとプロフィール画像は、ログインしている全ユーザーに表示されます。」とした。プロトタイプのファイルは承認時点の記録として直さない | 7-3 |
| 22 | プロフィール画像の保存形式（2026-12-06） | 256×256 の WebP。中身で形式を判定し、付加情報は消す | 8-2 |
| 23 | 器具一覧のボタンの配置（2026-12-06） | 「編集」をヘッダーの右上から件数の行の右端へ移す（ヘッダー右上はどの画面も自分のアイコンだけになる）。「条件をクリア」は絞り込みの行（診療科のチップの並び）の最後に置き、右端に寄せる。チップが入りきらないときは横にスクロールせず、次の行に折り返す（チップやボタンが隠れたり重なったりしないように）。プロトタイプのファイルは直さない | 7-3 |
| 24 | デモ用ユーザーの削除方法（2026-12-06） | ワーカーを増やさず、「デモで試す」を押したとき・本人が24時間後に使ったとき・コマンドの3つで削除する | 6-3 |
| 25 | 「デモで試す」の回数の制限（2026-12-06） | 同じ IP アドレスから3分間に10回まで | 6-3 |
| 26 | CI とマージの条件（2026-12-06） | GitHub Actions の backend・frontend の両方が成功しないと main にマージできない。**2026-12-08 に、docker・terraform を加えた4つに変更** | 11 |
| 27 | npm audit の対象（2026-12-06） | 公開する画面に入るライブラリだけ、high 以上で失敗にする | 11 |
| 28 | image_processing の版（2026-12-06） | CI の bundler-audit で 1.14.0 に重大な弱点（GHSA-jm85-wxjw-3vv5、GHSA-v99p-m5vm-fqqc）が見つかったため、2.3.0 に上げた。2 系は画像処理の本体を自分で指定するため、`ruby-vips` を Gemfile に追加した | 2、8-2 |
| 29 | 公開先（2026-12-06） | AWS（東京）。課題の条件（EC2・ECS・RDS のいずれかを使う、インフラをコードで管理する）に合わせ、CloudFront・ALB・ECS Fargate・RDS・S3 の構成を Terraform で作る。独自ドメインは使わない。無料クレジットの範囲で動かし、評価が終わったら `terraform destroy` で消す | 13 |
| 30 | 削除するときの DB のバックアップ（2026-12-08） | 評価後に消すときは、最後のバックアップを取らない | 13 |
| 31 | 本番の IP アドレスの決め方（2026-12-08） | CloudFront が付ける `CloudFront-Viewer-Address` を、`TRUST_CLOUDFRONT_VIEWER_ADDRESS=1` のときだけ使う。「デモで試す」はなくさない | 6-1 |
| 32 | 本番用の箱の OS の部品（2026-12-09） | 作るときに `apt-get upgrade` で最新にする。直った版がまだない弱点は、アプリから使われない部品のものなので残し、直った版が出たら箱を作り直す | 10、13 |
| 33 | 画像用 S3 の名前（2026-12-09） | 画像の URL は利用者のブラウザから見えるので、名前に AWS のアカウント番号を使わず、ランダムな8文字を付ける | 13 |

### 未決定のまま残すもの（要件定義書13-2と同じ）

- 初期登録する器具の種類・件数
- 使用するフリー素材の提供元

## 15. 実装の進め方（2026-12-03）

**機能ごと**に、バックエンド（API）→ フロントエンド（画面）の順で作り、その機能が画面から使える状態にしてから次の機能に進む。

- 1つの機能は1つのブランチ・1つのプルリクエストで作る。
- バックエンドが終わったところと、フロントエンドが終わったところで、それぞれ止まって確認してもらう。
- 各機能のテスト（RSpec、Vitest）は、その機能と一緒に書く。
- 画面は**承認済みのプロトタイプを前提**にし、見た目・文言・動きを再現する（7-3）。プロトタイプのダミーデータと localStorage の部分を、本物の API に置き換える形で作る。
- プロトタイプと違う見た目・動きにする場合や、プロトタイプにない部分（読み込み中・通信エラーの表示など）は、提案して確認してから作る。

| 段階 | 機能 | バックエンド | フロントエンド |
|---|---|---|---|
| 1 | 開発環境 | Rails・Docker・PostgreSQL・RSpec（完了） | React・Vite・Tailwind・Vitest、docker compose への追加 |
| 2 | 認証 | 登録・ログイン・ログアウト・`/api/me`（完了） | ログイン画面、アカウント登録画面、未ログイン時の移動、ログアウト |
| 3 | ホーム（進捗） | 器具・診療科のテーブル、CSV取り込み、`/api/progress`・`/api/departments` | ホーム画面、ヘッダーのアイコン |
| 4 | 器具一覧 | `/api/instruments`（検索・絞り込み） | 一覧画面、検索、習得状況の切り替え、診療科のシート |
| 5 | 器具詳細と習得状況 | `/api/instruments/:id`、`PUT`／`DELETE /api/instruments/:id/learning` | 詳細画面、スイッチ、クレジット、習得の目安 |
| 6 | まとめて編集 | `PATCH /api/learnings` | 編集モード、破棄の確認 |
| 7 | みんなの習得状況 | サンプルユーザー（`db:seed`。段階9から前倒し）、詳細のユーザー一覧、`/api/users/:id`、`/api/users/:id/learned_instruments` | 詳細のユーザー一覧、他のユーザーのホーム画面 |
| 8 | プロフィール | `PATCH /api/me`（画像の処理） | プロフィール編集画面 |
| 9 | デモ | `/api/demo_session`、24時間後の削除、`demo_users:cleanup`（サンプルユーザーは段階7で作成済み） | 「デモで試す」ボタン |
| 10 | 自動テスト（CI） | RuboCop・Brakeman・bundler-audit・RSpec | ESLint・型チェック・Vitest・ビルド・npm audit |
