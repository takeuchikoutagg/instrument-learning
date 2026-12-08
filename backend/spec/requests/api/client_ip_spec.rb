require "rails_helper"

# AWS（CloudFront → ALB → Rails）での通信元の住所の扱い。
# 回数制限とログイン記録で、CloudFront が教える本当の通信元（CloudFront-Viewer-Address）を使う
RSpec.describe "通信元の住所（CloudFront の後ろで動くとき）", type: :request do
  let!(:user) { create(:user, email: "tanaka@example.com", password: "password123") }

  def login(address, password: "wrong-password")
    post "/api/session",
      params: { email: "tanaka@example.com", password: password },
      headers: { "CloudFront-Viewer-Address" => "#{address}:443" },
      as: :json
  end

  def try_demo(address)
    post "/api/demo_session", headers: { "CloudFront-Viewer-Address" => "#{address}:443" }, as: :json
  end

  context "CloudFront の後ろで動いているとき（印あり）", :behind_cloudfront do
    it "ログインの回数制限は、本当の通信元ごとに数える（ほかの人の回数と合算しない）" do
      10.times { login("203.0.113.5") }
      login("203.0.113.5")
      expect(response).to have_http_status(:too_many_requests)

      login("198.51.100.7", password: "password123")
      expect(response).to have_http_status(:ok)
    end

    it "「デモで試す」の回数制限も、本当の通信元ごとに数える" do
      10.times { try_demo("203.0.113.5") }
      try_demo("203.0.113.5")
      expect(response).to have_http_status(:too_many_requests)

      try_demo("198.51.100.7")
      expect(response).to have_http_status(:created)
    end

    it "ログイン記録に本当の通信元を残す" do
      login("203.0.113.5", password: "password123")

      expect(user.sessions.last.ip_address).to eq "203.0.113.5"
    end
  end

  context "印がないとき（手元の開発環境など）" do
    it "偽のヘッダーを付けても、回数制限をすり抜けられない" do
      10.times { |i| login("203.0.113.#{i}") }
      login("198.51.100.7", password: "password123")

      expect(response).to have_http_status(:too_many_requests)
    end

    it "ログイン記録にも偽のヘッダーの住所は残さない" do
      login("203.0.113.5", password: "password123")

      expect(user.sessions.last.ip_address).to eq "127.0.0.1"
    end
  end
end
