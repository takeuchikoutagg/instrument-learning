module Api
  class InstrumentsController < ApplicationController
    # 器具一覧（設計5-3）。器具データを変更する API は作らない（要件8-3）
    def index
      result = InstrumentsQuery.new(
        Current.user,
        q: params[:q],
        status: params[:status],
        department_ids: params[:department_ids],
        after: params[:after]
      ).call

      render json: {
        instruments: result.instruments.map { |instrument| card_json(instrument, result.learned_ids) },
        total: result.total,
        next_cursor: result.next_cursor
      }
    end

    private

    def card_json(instrument, learned_ids)
      {
        id: instrument.id,
        name: instrument.name,
        image_url: instrument.image.attached? ? rails_blob_path(instrument.image, only_path: true) : nil,
        # カードの診療科は表示順に並べる
        departments: instrument.departments.sort_by { |d| [ d.position, d.id ] }.map { |d| { id: d.id, name: d.name } },
        learned: learned_ids.include?(instrument.id)
      }
    end
  end
end
