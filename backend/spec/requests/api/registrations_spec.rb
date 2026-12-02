require "rails_helper"

RSpec.describe "アカウント登録 API", type: :request do
  let(:valid_params) { { email: "new@example.com", password: "password123", nickname: "すずき" } }

  it "登録すると 201 を返し、ログイン状態になる" do
    post "/api/registration", params: valid_params, as: :json

    expect(response).to have_http_status(:created)
    expect(json).to include("nickname" => "すずき", "avatar_url" => nil)
    expect(json).not_to have_key("email")

    get "/api/me"
    expect(response).to have_http_status(:ok)
    expect(json["nickname"]).to eq "すずき"
  end

  it "入力に誤りがあると 422 と日本語のエラーを返し、登録しない" do
    expect {
      post "/api/registration", params: valid_params.merge(nickname: "", password: "short"), as: :json
    }.not_to change(User, :count)

    expect(response).to have_http_status(:unprocessable_content)
    expect(json["errors"]["nickname"]).to include "を入力してください"
    expect(json["errors"]["password"]).to be_present
  end

  it "登録済みのメールアドレスは 422" do
    create(:user, email: "new@example.com")
    post "/api/registration", params: valid_params.merge(email: "NEW@example.com"), as: :json

    expect(response).to have_http_status(:unprocessable_content)
    expect(json["errors"]["email"]).to be_present
  end

  it "kind を送っても通常のユーザーとして登録する" do
    post "/api/registration", params: valid_params.merge(kind: "sample"), as: :json

    expect(response).to have_http_status(:created)
    expect(User.find_by(email: "new@example.com")).to be_kind_regular
  end
end
