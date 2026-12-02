class Session < ApplicationRecord
  # ログイン状態を保つ期間（ログインしてから2週間）
  LIFETIME = 2.weeks

  belongs_to :user

  def expires_at
    created_at + LIFETIME
  end

  def expired?
    Time.current >= expires_at
  end
end
