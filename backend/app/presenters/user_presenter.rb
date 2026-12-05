# 他のユーザーの情報として返す内容。メールアドレスは返さない（要件3-3）
class UserPresenter
  include Rails.application.routes.url_helpers

  def initialize(user, viewer:)
    @user = user
    @viewer = viewer
  end

  def summary
    {
      id: @user.id,
      nickname: @user.nickname,
      avatar_url: @user.avatar.attached? ? rails_blob_path(@user.avatar, only_path: true) : nil,
      me: @user.id == @viewer.id
    }
  end
end
