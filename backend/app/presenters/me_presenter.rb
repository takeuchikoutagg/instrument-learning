# 自分の情報として返す内容。メールアドレスは返さない（要件3-3）
class MePresenter
  include Rails.application.routes.url_helpers

  def initialize(user)
    @user = user
  end

  def as_json(*)
    {
      id: @user.id,
      nickname: @user.nickname,
      avatar_url: @user.avatar.attached? ? rails_blob_path(@user.avatar, only_path: true) : nil
    }
  end
end
