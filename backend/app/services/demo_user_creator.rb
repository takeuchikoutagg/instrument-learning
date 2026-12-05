# 「デモで試す」のユーザーを作る（要件3-4、設計6-3）。
# 押すたびに新しく作るので、同時に試している人どうしの操作は混ざらない
class DemoUserCreator
  NICKNAME = "デモユーザー".freeze
  # 最初から習得済みにしておく器具（プロトタイプの DEMO_LEARNED と同じ）
  LEARNED_CODES = %w[pean kocher mosquito hegar scalpel-round retractor intestinal-clamp allis].freeze

  def call
    ActiveRecord::Base.transaction do
      user = User.create!(
        email: "demo-#{SecureRandom.hex(12)}@example.invalid",
        # 誰も知らないパスワード。ログアウトしたら、このユーザーには二度と入れない
        password: SecureRandom.base58(32),
        nickname: NICKNAME,
        kind: :demo
      )
      # 取り込まれていない器具は飛ばす
      Instrument.where(code: LEARNED_CODES).ids.each do |id|
        user.instrument_learnings.create!(instrument_id: id)
      end
      user
    end
  end
end
