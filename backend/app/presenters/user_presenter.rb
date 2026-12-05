# 他のユーザーの情報として返す内容。メールアドレスは返さない（要件3-3）
class UserPresenter
  def initialize(user, viewer:)
    @user = user
    @viewer = viewer
  end

  def summary
    {
      id: @user.id,
      nickname: @user.nickname,
      avatar_url: nil, # プロフィール画像は段階8で対応する
      me: @user.id == @viewer.id
    }
  end
end
