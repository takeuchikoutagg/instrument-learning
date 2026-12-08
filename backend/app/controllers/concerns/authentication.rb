# ログインしているかの確認（認証）と、ログイン状態の作成・削除。
# すべての API は、最初にログインを確認する。ログイン不要の API だけ allow_unauthenticated_access で外す。
module Authentication
  extend ActiveSupport::Concern

  SESSION_COOKIE = :session_id

  included do
    before_action :require_authentication
  end

  class_methods do
    def allow_unauthenticated_access(**options)
      skip_before_action :require_authentication, **options
    end
  end

  private

  def require_authentication
    resume_session || render_unauthenticated
  end

  def resume_session
    Current.session ||= find_session_by_cookie
  end

  def find_session_by_cookie
    session_id = cookies.signed[SESSION_COOKIE]
    return unless session_id

    session = Session.find_by(id: session_id)
    return unless session

    if session.expired?
      session.destroy
      cookies.delete(SESSION_COOKIE)
      return
    end

    # 作ってから24時間を過ぎたデモ用ユーザーは、その場で削除してログアウト状態にする（設計6-3）
    if session.user.expired_demo?
      DemoUserCleaner.new.delete(session.user)
      cookies.delete(SESSION_COOKIE)
      return
    end

    session
  end

  def render_unauthenticated
    render json: { errors: { base: [ "ログインしてください" ] } }, status: :unauthorized
  end

  def start_new_session_for(user)
    # ログインの前後でセッションを作り直し、CSRF トークンも新しくする
    reset_session
    user.sessions.create!(user_agent: request.user_agent, ip_address: ClientIp.of(request)).tap do |session|
      Current.session = session
      cookies.signed[SESSION_COOKIE] = {
        value: session.id,
        expires: session.expires_at,
        httponly: true,
        same_site: :lax,
        secure: Rails.env.production?
      }
    end
  end

  def terminate_session
    Current.session&.destroy
    Current.session = nil
    cookies.delete(SESSION_COOKIE)
    reset_session
  end
end
