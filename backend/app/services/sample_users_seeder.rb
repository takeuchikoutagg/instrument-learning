# デモ用のサンプルユーザー9人と、その習得状況を入れる（要件3-4、設計6-3）。
# プロトタイプ（prototype/index.html の SAMPLE_USERS）と同じ人・同じ習得状況にする。
# 何度実行しても同じ状態になる。器具の取り込み（instruments:import）のあとに実行する。
class SampleUsersSeeder
  # [ニックネーム, 習得済みの器具の code]。登録が古い順
  USERS = [
    [ "さとう", %w[pean kocher mosquito metzenbaum mayo-scissors cooper hegar toothed-forceps non-toothed-forceps scalpel-round retractor intestinal-clamp allis] ],
    [ "すずき", %w[pean kocher hegar scalpel-round retractor] ],
    [ "たかはし", %w[pean kocher mosquito mayo-scissors hegar toothed-forceps scalpel-round periosteal-elevator surgical-hammer osteotome] ],
    [ "たなか", %w[pean mosquito metzenbaum cooper hegar non-toothed-forceps scalpel-round renal-pelvis-forceps cystoscope] ],
    [ "いとう", %w[pean kocher scalpel-round] ],
    [ "わたなべ", %w[pean kocher mosquito hegar adson gelpi rongeur brain-spatula frazier-suction bipolar-forceps] ],
    [ "やまもと", %w[pean hegar scalpel-round retractor intestinal-clamp allis babcock abdominal-retractor] ],
    [ "なかむら", [] ],
    [ "こばやし", %w[pean kocher metzenbaum mayo-scissors cooper hegar scalpel-round] ]
  ].freeze

  # 戻り値：見つからなかった器具の code（取り込まれていない器具は飛ばす）
  def call
    instruments = Instrument.where(code: USERS.flat_map(&:last)).index_by(&:code)
    missing = []

    ActiveRecord::Base.transaction do
      USERS.each.with_index(1) do |(nickname, codes), n|
        user = User.find_or_initialize_by(email: "sample#{n}@example.invalid")
        if user.new_record?
          # 誰もログインできないように、パスワードは毎回ランダムにする
          user.password = SecureRandom.base58(32)
          user.kind = :sample
        end
        user.nickname = nickname
        user.save!

        missing.concat(codes.reject { |code| instruments.key?(code) })
        ids = codes.filter_map { |code| instruments[code]&.id }
        user.instrument_learnings.where.not(instrument_id: ids).delete_all
        (ids - user.instrument_learnings.pluck(:instrument_id)).each do |id|
          user.instrument_learnings.create!(instrument_id: id)
        end
      end
    end

    missing.uniq
  end
end
