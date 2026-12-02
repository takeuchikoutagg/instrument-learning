module Api
  class RegistrationsController < ApplicationController
    allow_unauthenticated_access only: :create

    def create
      # kind は受け付けない（常に通常のユーザー）
      user = User.new(params.permit(:email, :password, :nickname))

      if user.save
        start_new_session_for(user)
        render json: MePresenter.new(user).as_json, status: :created
      else
        render_errors(user.errors.to_hash)
      end
    end
  end
end
