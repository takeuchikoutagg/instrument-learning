module Api
  # /api で始まる、存在しない URL。ほかの API と同じ形の JSON で 404 を返す
  class NotFoundController < ActionController::API
    def show
      render json: { errors: { base: [ "見つかりませんでした" ] } }, status: :not_found
    end
  end
end
