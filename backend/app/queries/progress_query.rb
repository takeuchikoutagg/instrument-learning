# ユーザーの学習進捗（全体と診療科ごと）を数える（要件4-1、4-2）。
# 共通器具（複数の診療科に所属する器具）は、全体では1つとして数える（要件7章）。
class ProgressQuery
  def initialize(user)
    @user = user
  end

  def call
    { overall: overall, departments: departments }
  end

  private

  def overall
    total = Instrument.count
    # 習得状況はユーザー×器具で1行なので、行数がそのまま習得した器具の数になる
    learned = @user.instrument_learnings.count
    { total: total, learned: learned, rate: rate(learned, total) }
  end

  def departments
    learned_ids = @user.instrument_learnings.select(:instrument_id)

    rows = Department.ordered
      .left_joins(:instrument_departments)
      .group(:id, :name, :position)
      .pluck(
        :id, :name,
        Arel.sql("COUNT(instrument_departments.instrument_id)"),
        Arel.sql("COUNT(instrument_departments.instrument_id) FILTER (WHERE instrument_departments.instrument_id IN (#{learned_ids.to_sql}))")
      )

    rows.map do |id, name, total, learned|
      { id: id, name: name, total: total, learned: learned, rate: rate(learned, total) }
    end
  end

  # 四捨五入した整数。器具が0件なら0（設計5-3）
  def rate(learned, total)
    return 0 if total.zero?

    (learned * 100.0 / total).round
  end
end
