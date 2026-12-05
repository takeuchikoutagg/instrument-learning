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

    # 器具詳細（設計5-3）。learned はログイン中のユーザーの習得状況。
    # everyone はみんなの習得状況（ユーザー一覧は各20人まで。?all_users=true で全員）
    def show
      instrument = Instrument.includes(:departments, image_attachment: :blob).find(params[:id])
      learned = Current.user.instrument_learnings.exists?(instrument_id: instrument.id)
      everyone = EveryoneQuery.new(instrument, Current.user, all_users: params[:all_users] == "true").call

      render json: InstrumentPresenter.new(instrument, learned: learned).detail(everyone: everyone)
    end
  end
end
