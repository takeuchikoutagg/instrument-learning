# 習得状況。ユーザー×器具で1行だけ持ち、行があれば習得済み（設計4-3）
class InstrumentLearning < ApplicationRecord
  belongs_to :user
  belongs_to :instrument

  validates :instrument_id, uniqueness: { scope: :user_id }
end
