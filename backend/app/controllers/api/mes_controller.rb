module Api
  class MesController < ApplicationController
    def show
      render json: MePresenter.new(Current.user).as_json
    end
  end
end
