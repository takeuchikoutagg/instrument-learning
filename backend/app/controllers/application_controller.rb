class ApplicationController < ActionController::API
  include ActionController::Cookies
  include ActionController::RequestForgeryProtection
  include Authentication

  # CSRF 対策：画面は CSRF-TOKEN Cookie の値を X-CSRF-Token ヘッダーで送る
  # ログインしていない（401）など、途中で止まったレスポンスにもトークンを付けるため最初にも設定する。
  # ログイン・ログアウトではトークンが作り直されるので、最後にも設定する。
  # 環境ごとの設定（テスト環境では無効）を API 用のコントローラーにも反映する
  self.allow_forgery_protection = Rails.application.config.action_controller.allow_forgery_protection != false
  protect_from_forgery with: :exception
  prepend_before_action :set_csrf_cookie
  after_action :set_csrf_cookie

  rescue_from ActiveRecord::RecordNotFound do
    render json: { errors: { base: [ "見つかりませんでした" ] } }, status: :not_found
  end

  rescue_from ActionController::InvalidAuthenticityToken do
    render json: { errors: { base: [ "不正なリクエストです。画面を読み込み直してください" ] } }, status: :forbidden
  end

  private

  def set_csrf_cookie
    cookies["CSRF-TOKEN"] = {
      value: form_authenticity_token,
      same_site: :lax,
      secure: Rails.env.production?
    }
  end

  def render_errors(errors, status: :unprocessable_content)
    render json: { errors: errors }, status: status
  end
end
