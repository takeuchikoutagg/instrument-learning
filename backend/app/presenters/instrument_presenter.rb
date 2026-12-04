# 器具を API で返す形にする。一覧のカードと詳細で同じ形を使う（設計5-3）
class InstrumentPresenter
  include Rails.application.routes.url_helpers

  def initialize(instrument, learned:)
    @instrument = instrument
    @learned = learned
  end

  # 一覧のカード
  def card
    {
      id: @instrument.id,
      name: @instrument.name,
      image_url: image_url,
      # 診療科は表示順に並べる
      departments: @instrument.departments.sort_by { |d| [ d.position, d.id ] }.map { |d| { id: d.id, name: d.name } },
      learned: @learned
    }
  end

  # 詳細。カードに写真のクレジットを加える（要件8-2）。
  # みんなの習得状況（everyone）は段階7で追加する
  def detail
    card.merge(
      image_credit: {
        author: @instrument.image_author,
        license: @instrument.image_license,
        source_url: @instrument.image_source_url
      }
    )
  end

  private

  def image_url
    @instrument.image.attached? ? rails_blob_path(@instrument.image, only_path: true) : nil
  end
end
