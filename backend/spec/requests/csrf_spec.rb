require "rails_helper"

RSpec.describe "CSRF 対策", type: :request do
  around do |example|
    # テスト環境では標準で無効なので、このテストだけ有効にする
    original = ApplicationController.allow_forgery_protection
    ApplicationController.allow_forgery_protection = true
    example.run
  ensure
    ApplicationController.allow_forgery_protection = original
  end

  let!(:user) { create(:user, email: "tanaka@example.com", password: "password123") }
  let(:login_params) { { email: "tanaka@example.com", password: "password123" } }

  it "ログインしていない 401 のレスポンスにも CSRF-TOKEN Cookie が付く（JavaScript から読める）" do
    get "/api/me"

    expect(response).to have_http_status(:unauthorized)
    cookie = Array(response.headers["Set-Cookie"]).join("\n").lines.find { |line| line.start_with?("CSRF-TOKEN=") }
    expect(cookie).to be_present
    expect(cookie).not_to match(/httponly/i)
  end

  it "トークンなしの POST は 403" do
    get "/api/me"
    post "/api/session", params: login_params, as: :json

    expect(response).to have_http_status(:forbidden)
    expect(json["errors"]["base"]).to be_present
  end

  it "間違ったトークンの POST は 403" do
    get "/api/me"
    post "/api/session", params: login_params, headers: { "X-CSRF-Token" => "wrong" }, as: :json

    expect(response).to have_http_status(:forbidden)
  end

  it "Cookie のトークンを X-CSRF-Token ヘッダーで送れば成功する。ログイン後は新しいトークンを使う" do
    get "/api/me"
    post "/api/session", params: login_params, headers: { "X-CSRF-Token" => cookies["CSRF-TOKEN"] }, as: :json
    expect(response).to have_http_status(:ok)

    delete "/api/session", headers: { "X-CSRF-Token" => cookies["CSRF-TOKEN"] }
    expect(response).to have_http_status(:no_content)
  end
end
