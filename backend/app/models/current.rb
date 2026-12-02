# 今のリクエストのログイン中ユーザー。認可は必ずここから取ったユーザーで行う
class Current < ActiveSupport::CurrentAttributes
  attribute :session
  delegate :user, to: :session, allow_nil: true
end
