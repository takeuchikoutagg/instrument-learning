class User < ApplicationRecord
  PASSWORD_LENGTH = 8..72
  # 「デモで試す」で作ったユーザーを残しておく時間（設計6-3）
  DEMO_LIFETIME = 24.hours
  NICKNAME_MAX_LENGTH = 20

  has_secure_password
  has_many :sessions, dependent: :delete_all
  has_many :instrument_learnings, dependent: :delete_all

  # プロフィール画像（任意）。AvatarProcessor で 256×256 の WebP に作り直したものだけを保存する
  has_one_attached :avatar

  # regular：通常のユーザー、sample：サンプルユーザー、demo：「デモで試す」で作られたユーザー
  enum :kind, { regular: "regular", sample: "sample", demo: "demo" }, prefix: true, validate: true

  # 人数・ユーザー一覧・他のユーザーのホームに出す人（設計6-3）。
  # 自分以外のデモ用ユーザーは出さない。並びは登録が古い順（ランキングはしない）
  scope :visible_to, ->(viewer) { where.not(kind: :demo).or(where(id: viewer.id)).order(:created_at, :id) }

  # 作ってから24時間を過ぎたデモ用ユーザー
  scope :expired_demo, -> { kind_demo.where(created_at: ..DEMO_LIFETIME.ago) }

  normalizes :email, with: ->(email) { email.strip.downcase }
  normalizes :nickname, with: ->(nickname) { nickname.strip }

  validates :email, presence: true,
                    format: { with: URI::MailTo::EMAIL_REGEXP, allow_blank: true },
                    uniqueness: { case_sensitive: false }
  validates :password, length: { in: PASSWORD_LENGTH }, allow_nil: true
  validates :nickname, presence: true, length: { maximum: NICKNAME_MAX_LENGTH }

  def expired_demo?
    kind_demo? && created_at <= DEMO_LIFETIME.ago
  end
end
