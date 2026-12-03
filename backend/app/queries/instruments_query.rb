# 器具一覧の検索・絞り込み（要件5章）。3つの条件はすべて AND で組み合わせる（要件5-6）。
# 共通器具（複数の診療科に所属する器具）は1回だけ返す（要件5-2、5-5）。
# 無限スクロールのため、ID 順に30件ずつ返す。
class InstrumentsQuery
  PER_PAGE = 30
  STATUSES = %w[all learned unlearned].freeze

  Result = Data.define(:instruments, :learned_ids, :total, :next_cursor)

  def initialize(user, q: nil, status: nil, department_ids: nil, after: nil)
    @user = user
    @q = q.to_s.strip
    @status = STATUSES.include?(status) ? status : "all"
    @department_ids = Array(department_ids).filter_map { |id| Integer(id.to_s, exception: false) }.uniq
    @after = Integer(after.to_s, exception: false)
  end

  def call
    scope = filtered
    total = scope.count

    page = scope
      .then { |s| @after ? s.where("instruments.id > ?", @after) : s }
      .order(:id)
      .limit(PER_PAGE + 1)
      .includes(:departments, image_attachment: :blob)
      .to_a
    has_more = page.size > PER_PAGE
    instruments = page.first(PER_PAGE)

    Result.new(
      instruments: instruments,
      learned_ids: @user.instrument_learnings.where(instrument_id: instruments.map(&:id)).pluck(:instrument_id).to_set,
      total: total,
      next_cursor: has_more ? instruments.last.id : nil
    )
  end

  private

  def filtered
    scope = Instrument.all

    # 器具名の部分一致。% や _ も普通の文字として探す
    scope = scope.where("instruments.name ILIKE ?", "%#{ActiveRecord::Base.sanitize_sql_like(@q)}%") if @q.present?

    # 習得状況は、常にログイン中のユーザーの分だけで決める
    learned = InstrumentLearning.where(user_id: @user.id).select(:instrument_id)
    scope = scope.where(id: learned) if @status == "learned"
    scope = scope.where.not(id: learned) if @status == "unlearned"

    # 選んだ診療科の「いずれか」に所属する器具。EXISTS で調べるので、共通器具が重ならない
    if @department_ids.any?
      in_departments = InstrumentDepartment
        .where("instrument_departments.instrument_id = instruments.id")
        .where(department_id: @department_ids)
      scope = scope.where(in_departments.arel.exists)
    end

    scope
  end
end
