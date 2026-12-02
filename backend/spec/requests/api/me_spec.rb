require "rails_helper"

RSpec.describe "自分の情報 API", type: :request do
  let(:user) { create(:user, nickname: "たなか") }

  it "ログインしていなければ 401 と日本語のエラーを返す" do
    get "/api/me"

    expect(response).to have_http_status(:unauthorized)
    expect(json).to eq("errors" => { "base" => [ "ログインしてください" ] })
  end

  it "自分のニックネームなどを返し、メールアドレスは返さない" do
    sign_in user
    get "/api/me"

    expect(response).to have_http_status(:ok)
    expect(json).to eq("id" => user.id, "nickname" => "たなか", "avatar_url" => nil)
    expect(response.body).not_to include(user.email)
  end

  it "ログインしてから2週間たつと Cookie の期限が切れて 401 になる" do
    sign_in user

    travel 2.weeks + 1.second
    get "/api/me"
    expect(response).to have_http_status(:unauthorized)
  end

  it "Cookie が残っていても、サーバー側で2週間たったセッションは無効にして削除する" do
    sign_in user
    Session.last.update!(created_at: 2.weeks.ago - 1.second)

    expect { get "/api/me" }.to change(Session, :count).by(-1)
    expect(response).to have_http_status(:unauthorized)
  end

  it "改ざんした Cookie ではログインできない" do
    other = create(:user)
    other_session = other.sessions.create!
    cookies[:session_id] = other_session.id.to_s # 署名なし

    get "/api/me"
    expect(response).to have_http_status(:unauthorized)
  end
end
