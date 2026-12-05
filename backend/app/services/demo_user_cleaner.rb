# 「デモで試す」で作ったデモ用ユーザーを削除する（設計6-3）。
# 習得状況・ログイン状態・プロフィール画像も一緒に消す
class DemoUserCleaner
  # 24時間を過ぎたデモ用ユーザーをまとめて削除する。消した人数を返す
  def call
    User.expired_demo.find_each.count { |user| delete(user) }
  end

  def delete(user)
    raise ArgumentError, "デモ用ユーザー以外は削除しない" unless user.kind_demo?

    user.avatar.purge if user.avatar.attached?
    user.destroy!
  end
end
