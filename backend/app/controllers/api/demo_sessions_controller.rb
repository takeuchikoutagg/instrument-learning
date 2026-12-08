module Api
  # POST /api/demo_session：「デモで試す」（要件3-4、設計6-3）
  class DemoSessionsController < ApplicationController
    allow_unauthenticated_access only: :create

    # 連打で大量に作られないよう、ログインと同じく同じ IP アドレスから3分間に10回まで（住所は ClientIp で決める）
    rate_limit to: 10, within: 3.minutes, only: :create, by: -> { ClientIp.of(request) }, with: -> {
      render_errors({ base: [ "試す回数が多すぎます。しばらくしてからお試しください" ] }, status: :too_many_requests)
    }

    def create
      # 先に、24時間を過ぎたデモ用ユーザーを片付ける
      DemoUserCleaner.new.call

      user = DemoUserCreator.new.call
      start_new_session_for(user)
      render json: MePresenter.new(user).as_json, status: :created
    end
  end
end
