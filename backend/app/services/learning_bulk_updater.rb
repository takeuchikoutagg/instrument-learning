# 習得状況をまとめて変更する（要件5-7「編集モードの保存」、設計5-3）。
# - 常に渡されたユーザー（ログイン中のユーザー）の分だけを変える
# - 1つのトランザクションで行い、1件でも誤りがあれば何も変えない
class LearningBulkUpdater
  MAX_CHANGES = 1000

  class Invalid < StandardError; end

  # changes：[{ "instrument_id" => 3, "learned" => true }, ...]
  def initialize(user, changes)
    @user = user
    @changes = changes
  end

  def call
    learn_ids, unlearn_ids = validated_ids

    ActiveRecord::Base.transaction do
      if learn_ids.any?
        # すでに習得済みの器具は何もしない（一意の制約で重複しない）
        InstrumentLearning.insert_all(
          learn_ids.map { |id| { user_id: @user.id, instrument_id: id } },
          unique_by: %i[user_id instrument_id]
        )
      end
      @user.instrument_learnings.where(instrument_id: unlearn_ids).delete_all if unlearn_ids.any?
    end

    learn_ids.size + unlearn_ids.size
  end

  private

  def validated_ids
    raise Invalid, "変更の内容がありません" unless @changes.is_a?(Array) && @changes.any?
    raise Invalid, "一度に保存できるのは#{MAX_CHANGES}件までです" if @changes.size > MAX_CHANGES

    pairs = @changes.map do |change|
      id = Integer(change["instrument_id"].to_s, exception: false)
      learned = change["learned"]
      raise Invalid, "変更の内容が正しくありません" if id.nil? || ![ true, false ].include?(learned)

      [ id, learned ]
    end

    ids = pairs.map(&:first)
    raise Invalid, "同じ器具が2回含まれています" if ids.uniq.size != ids.size
    raise Invalid, "存在しない器具が含まれています" if Instrument.where(id: ids).count != ids.size

    [ pairs.select(&:last).map(&:first), pairs.reject(&:last).map(&:first) ]
  end
end
