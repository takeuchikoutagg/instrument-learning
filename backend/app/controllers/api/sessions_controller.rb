module Api
  class SessionsController < ApplicationController
    allow_unauthenticated_access only: :create

    # 同じ IP アドレスから3分間に10回まで（設計6-1）。住所は ClientIp で決める（AWS では CloudFront の住所にならないように）
    rate_limit to: 10, within: 3.minutes, only: :create, by: -> { ClientIp.of(request) }, with: -> {
      render_errors({ base: [ "ログインの試行回数が多すぎます。しばらくしてからお試しください" ] }, status: :too_many_requests)
    }

    def create
      user = User.authenticate_by(email: params[:email].to_s, password: params[:password].to_s)

      if user
        start_new_session_for(user)
        render json: MePresenter.new(user).as_json
      else
        render_errors({ base: [ "メールアドレスまたはパスワードが違います" ] }, status: :unauthorized)
      end
    end

    def destroy
      terminate_session
      head :no_content
    end
  end
end
