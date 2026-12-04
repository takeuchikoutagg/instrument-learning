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
        instruments: result.instruments.map do |instrument|
          InstrumentPresenter.new(instrument, learned: result.learned_ids.include?(instrument.id)).card
        end,
        total: result.total,
        next_cursor: result.next_cursor
      }
    end

    # 器具詳細（設計5-3）。習得状況はログイン中のユーザーの分だけ
    def show
      instrument = Instrument.includes(:departments, image_attachment: :blob).find(params[:id])
      learned = Current.user.instrument_learnings.exists?(instrument_id: instrument.id)

      render json: InstrumentPresenter.new(instrument, learned: learned).detail
    end
  end
end
