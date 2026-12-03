require "rails_helper"

RSpec.describe "診療科 API", type: :request do
  it "ログインしていなければ 401" do
    get "/api/departments"
    expect(response).to have_http_status(:unauthorized)
  end

  it "診療科を表示順に返す" do
    create(:department, name: "その他", position: 99)
    create(:department, name: "整形外科", position: 1)
    create(:department, name: "消化器外科", position: 2)
    sign_in create(:user)

    get "/api/departments"

    expect(response).to have_http_status(:ok)
    expect(json["departments"].map { |d| d["name"] }).to eq %w[整形外科 消化器外科 その他]
    expect(json["departments"].first.keys).to eq %w[id name]
  end
end
