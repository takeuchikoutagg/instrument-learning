module Api
  # 他のユーザーのホーム（要件4-5、設計5-3）。閲覧だけで、変える API はない。
  # 自分以外のデモ用ユーザー・存在しないユーザーは 404。メールアドレスは返さない
  class UsersController < ApplicationController
    before_action :set_user

    # GET /api/users/:id：プロフィールと進捗
    def show
      render json: UserPresenter.new(@user, viewer: Current.user).summary.merge(
        progress: ProgressQuery.new(@user).call
      )
    end

    # GET /api/users/:id/learned_instruments：その人の習得済みの器具。30件ずつ（器具一覧と同じ形）
    def learned_instruments
      result = InstrumentsQuery.new(@user, status: "learned", after: params[:after]).call
      # カードの learned は、見ている自分の習得状況
      viewer_learned = Current.user.instrument_learnings.where(instrument_id: result.instruments.map(&:id)).pluck(:instrument_id).to_set

      render json: {
        instruments: result.instruments.map { |i| InstrumentPresenter.new(i, learned: viewer_learned.include?(i.id)).card },
        total: result.total,
        next_cursor: result.next_cursor
      }
    end

    private

    def set_user
      @user = User.visible_to(Current.user).find(params[:id])
    end
  end
end
