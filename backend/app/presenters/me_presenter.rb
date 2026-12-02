# 自分の情報として返す内容。メールアドレスは返さない（要件3-3）
class MePresenter
  def initialize(user)
    @user = user
  end

  def as_json(*)
    {
      id: @user.id,
      nickname: @user.nickname,
      avatar_url: nil # プロフィール画像は後の段階で対応する
    }
  end
end
