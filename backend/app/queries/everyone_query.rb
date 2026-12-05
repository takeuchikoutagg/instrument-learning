# 器具詳細の「みんなの習得状況」（要件6-2、設計5-3）。
# 数える人・並べる人は User.visible_to（自分を含め、自分以外のデモ用ユーザーは除く）
class EveryoneQuery
  LIST_LIMIT = 20

  def initialize(instrument, viewer, all_users: false)
    @instrument = instrument
    @viewer = viewer
    @all_users = all_users
  end

  def call
    visible = User.visible_to(@viewer)
    learner_ids = InstrumentLearning.where(instrument_id: @instrument.id).select(:user_id)
    learned_scope = visible.where(id: learner_ids)
    unlearned_scope = visible.where.not(id: learner_ids)

    users = visible.count
    learned = learned_scope.count
    unlearned = users - learned
    learned_users = list(learned_scope)
    unlearned_users = list(unlearned_scope)

    {
      users: users,
      learned: learned,
      rate: users.zero? ? 0 : (learned * 100.0 / users).round,
      learned_users: learned_users,
      unlearned_users: unlearned_users,
      more_learned: learned - learned_users.size,
      more_unlearned: unlearned - unlearned_users.size
    }
  end

  private

  # ニックネームとプロフィール画像だけを返す。メールアドレスは返さない
  def list(scope)
    scope = scope.limit(LIST_LIMIT) unless @all_users
    scope.includes(avatar_attachment: :blob).map { |user| UserPresenter.new(user, viewer: @viewer).summary }
  end
end
