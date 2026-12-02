require "rails_helper"

RSpec.describe "ログイン・ログアウト API", type: :request do
  let!(:user) { create(:user, email: "tanaka@example.com", password: "password123", nickname: "たなか") }

  describe "POST /api/session" do
    it "正しいメールアドレスとパスワードでログインできる" do
      post "/api/session", params: { email: "tanaka@example.com", password: "password123" }, as: :json

      expect(response).to have_http_status(:ok)
      expect(json).to eq("id" => user.id, "nickname" => "たなか", "avatar_url" => nil)
    end

    it "メールアドレスの大文字・小文字は区別しない" do
      post "/api/session", params: { email: "TANAKA@example.com", password: "password123" }, as: :json
      expect(response).to have_http_status(:ok)
    end

    it "ログイン状態の Cookie は HttpOnly・SameSite=Lax で、期限は2週間" do
      freeze_time do
        post "/api/session", params: { email: "tanaka@example.com", password: "password123" }, as: :json

        cookie = Array(response.headers["Set-Cookie"]).join("\n").lines.find { |line| line.start_with?("session_id=") }
        expect(cookie).to match(/httponly/i)
        expect(cookie).to match(/samesite=lax/i)
        expect(cookie).to include(2.weeks.from_now.httpdate)
      end
    end

    it "パスワードが違うと 401（どちらが違うかは言わない）" do
      post "/api/session", params: { email: "tanaka@example.com", password: "wrong-password" }, as: :json

      expect(response).to have_http_status(:unauthorized)
      expect(json["errors"]["base"]).to eq [ "メールアドレスまたはパスワードが違います" ]
    end

    it "登録されていないメールアドレスも同じ 401" do
      post "/api/session", params: { email: "nobody@example.com", password: "password123" }, as: :json

      expect(response).to have_http_status(:unauthorized)
      expect(json["errors"]["base"]).to eq [ "メールアドレスまたはパスワードが違います" ]
    end

    context "回数制限" do
      it "同じ IP アドレスから3分間に10回まで。11回目は 429" do
        10.times do
          post "/api/session", params: { email: "tanaka@example.com", password: "wrong-password" }, as: :json
          expect(response).to have_http_status(:unauthorized)
        end

        post "/api/session", params: { email: "tanaka@example.com", password: "password123" }, as: :json
        expect(response).to have_http_status(:too_many_requests)
        expect(json["errors"]["base"]).to be_present

        travel 3.minutes + 1.second
        post "/api/session", params: { email: "tanaka@example.com", password: "password123" }, as: :json
        expect(response).to have_http_status(:ok)
      end
    end
  end

  describe "DELETE /api/session" do
    it "ログアウトすると 204 を返し、以後はログインが必要になる" do
      sign_in user

      expect { delete "/api/session" }.to change(Session, :count).by(-1)
      expect(response).to have_http_status(:no_content)

      get "/api/me"
      expect(response).to have_http_status(:unauthorized)
    end

    it "ログインしていなければ 401" do
      delete "/api/session"
      expect(response).to have_http_status(:unauthorized)
    end
  end
end
