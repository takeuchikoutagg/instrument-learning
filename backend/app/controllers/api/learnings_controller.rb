module Api
  # 自分の習得状況を1件ずつ変える（要件6-1、設計5-2）。
  # 常にログイン中のユーザーの分だけを変える。リクエストの user_id は受け付けない
  class LearningsController < ApplicationController
    before_action :set_instrument

    # PUT /api/instruments/:instrument_id/learning：習得済みにする。すでに習得済みでもよい
    def update
      # 同時に2回送られても、DB の一意の制約で1行だけになる（重複は何もしない）
      InstrumentLearning.insert(
        { user_id: Current.user.id, instrument_id: @instrument.id },
        unique_by: %i[user_id instrument_id]
      )
      head :no_content
    end

    # DELETE /api/instruments/:instrument_id/learning：未習得に戻す。すでに未習得でもよい
    def destroy
      Current.user.instrument_learnings.where(instrument_id: @instrument.id).delete_all
      head :no_content
    end

    private

    def set_instrument
      @instrument = Instrument.find(params[:instrument_id])
    end
  end
end
