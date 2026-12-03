module Api
  class ProgressesController < ApplicationController
    # 常にログイン中のユーザーの進捗だけを返す
    def show
      render json: ProgressQuery.new(Current.user).call
    end
  end
end
