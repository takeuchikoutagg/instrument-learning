class User < ApplicationRecord
  PASSWORD_LENGTH = 8..72
  NICKNAME_MAX_LENGTH = 20

  has_secure_password
  has_many :sessions, dependent: :delete_all
  has_many :instrument_learnings, dependent: :delete_all

  # regular：通常のユーザー、sample：サンプルユーザー、demo：「デモで試す」で作られたユーザー
  enum :kind, { regular: "regular", sample: "sample", demo: "demo" }, prefix: true, validate: true

  normalizes :email, with: ->(email) { email.strip.downcase }
  normalizes :nickname, with: ->(nickname) { nickname.strip }

  validates :email, presence: true,
                    format: { with: URI::MailTo::EMAIL_REGEXP, allow_blank: true },
                    uniqueness: { case_sensitive: false }
  validates :password, length: { in: PASSWORD_LENGTH }, allow_nil: true
  validates :nickname, presence: true, length: { maximum: NICKNAME_MAX_LENGTH }
end
