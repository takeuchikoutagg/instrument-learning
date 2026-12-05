require "rails_helper"

RSpec.describe "器具詳細 API", type: :request do
  let(:user) { create(:user) }
  let!(:ortho) { create(:department, name: "整形外科", position: 1) }
  let!(:gastro) { create(:department, name: "消化器外科", position: 2) }
  let!(:pean) do
    create(:instrument, name: "ペアン鉗子", in_departments: [ gastro, ortho ],
                        image_author: "作者名", image_license: "CC BY 4.0", image_source_url: "https://example.com/pean")
  end

  it "ログインしていなければ 401" do
    get "/api/instruments/#{pean.id}"
    expect(response).to have_http_status(:unauthorized)
  end

  context "ログイン中" do
    before { sign_in user }

    it "名前・診療科（表示順）・写真のクレジット・自分の習得状況を返す" do
      get "/api/instruments/#{pean.id}"

      expect(response).to have_http_status(:ok)
      expect(json).to eq(
        "id" => pean.id, "name" => "ペアン鉗子", "image_url" => nil,
        "departments" => [ { "id" => ortho.id, "name" => "整形外科" }, { "id" => gastro.id, "name" => "消化器外科" } ],
        "learned" => false,
        "image_credit" => { "author" => "作者名", "license" => "CC BY 4.0", "source_url" => "https://example.com/pean" },
        "everyone" => {
          "users" => 1, "learned" => 0, "rate" => 0,
          "learned_users" => [],
          "unlearned_users" => [ { "id" => user.id, "nickname" => user.nickname, "avatar_url" => nil, "me" => true } ],
          "more_learned" => 0, "more_unlearned" => 0
        }
      )
    end

    it "自分が習得済みなら learned は true。他人の習得状況は関係ない" do
      create(:user).instrument_learnings.create!(instrument: pean)
      get "/api/instruments/#{pean.id}"
      expect(json["learned"]).to be false

      user.instrument_learnings.create!(instrument: pean)
      get "/api/instruments/#{pean.id}"
      expect(json["learned"]).to be true
    end

    it "写真があれば image_url を返す" do
      pean.image.attach(io: Rails.root.join("spec/fixtures/files/sample.png").open, filename: "pean.png")
      get "/api/instruments/#{pean.id}"

      expect(json["image_url"]).to start_with("/rails/active_storage/")
    end

    it "存在しない器具は 404" do
      get "/api/instruments/0"

      expect(response).to have_http_status(:not_found)
      expect(json["errors"]["base"]).to be_present
    end
  end
end
