require "rails_helper"

RSpec.describe "他のユーザーのホーム API", type: :request do
  let!(:ortho) { create(:department, name: "整形外科", position: 1) }
  let!(:gastro) { create(:department, name: "消化器外科", position: 2) }
  let!(:pean) { create(:instrument, name: "ペアン鉗子", in_departments: [ ortho, gastro ]) }
  let!(:kocher) { create(:instrument, name: "コッヘル鉗子", in_departments: [ ortho ]) }
  let!(:allis) { create(:instrument, name: "アリス鉗子", in_departments: [ gastro ]) }

  let(:me_user) { create(:user, nickname: "わたし") }
  let(:sato) { create(:user, nickname: "さとう", kind: :sample) }

  before do
    sato.instrument_learnings.create!(instrument: pean)
    sato.instrument_learnings.create!(instrument: allis)
    me_user.instrument_learnings.create!(instrument: kocher)
  end

  it "ログインしていなければ 401" do
    get "/api/users/#{sato.id}"
    expect(response).to have_http_status(:unauthorized)
  end

  context "ログイン中" do
    before { sign_in me_user }

    it "その人のニックネームと、その人の習得状況で計算した進捗を返す。メールアドレスは返さない" do
      get "/api/users/#{sato.id}"

      expect(response).to have_http_status(:ok)
      expect(json).to include("id" => sato.id, "nickname" => "さとう", "avatar_url" => nil, "me" => false)
      expect(json["progress"]["overall"]).to eq("total" => 3, "learned" => 2, "rate" => 67)
      expect(json["progress"]["departments"].map { |d| [ d["name"], d["learned"] ] }).to eq [ [ "整形外科", 1 ], [ "消化器外科", 2 ] ]
      expect(response.body).not_to include(sato.email)
    end

    it "自分を指定すると me: true" do
      get "/api/users/#{me_user.id}"
      expect(json["me"]).to be true
    end

    it "習得済みの器具を ID 順に返す。カードの learned は見ている自分の習得状況" do
      get "/api/users/#{sato.id}/learned_instruments"

      expect(json["instruments"].map { |i| [ i["name"], i["learned"] ] }).to eq [ [ "ペアン鉗子", false ], [ "アリス鉗子", false ] ]
      expect(json).to include("total" => 2, "next_cursor" => nil)
      expect(response.body).not_to include(sato.email)
    end

    it "習得済みの器具は30件ずつ、重複なく返す" do
      31.times { |n| sato.instrument_learnings.create!(instrument: create(:instrument, name: "追加#{n}", in_departments: [ ortho ])) }

      get "/api/users/#{sato.id}/learned_instruments"
      first = json
      get "/api/users/#{sato.id}/learned_instruments", params: { after: first["next_cursor"] }
      second = json

      expect(first["instruments"].size).to eq 30
      expect(second["instruments"].size).to eq 3
      expect(first["total"]).to eq 33
      ids = (first["instruments"] + second["instruments"]).map { |i| i["id"] }
      expect(ids).to eq sato.instrument_learnings.order(:instrument_id).pluck(:instrument_id)
    end

    it "自分以外のデモ用ユーザーは 404" do
      demo = create(:user, kind: :demo)

      get "/api/users/#{demo.id}"
      expect(response).to have_http_status(:not_found)
      get "/api/users/#{demo.id}/learned_instruments"
      expect(response).to have_http_status(:not_found)
    end

    it "存在しないユーザーは 404" do
      get "/api/users/0"
      expect(response).to have_http_status(:not_found)
    end

    it "他のユーザーを変える API はない（どれも 404 で、何も変わらない）" do
      patch "/api/users/#{sato.id}", params: { nickname: "x" }, as: :json
      expect(response).to have_http_status(:not_found)
      delete "/api/users/#{sato.id}"
      expect(response).to have_http_status(:not_found)
      put "/api/users/#{sato.id}/learned_instruments", params: { instrument_id: kocher.id }, as: :json
      expect(response).to have_http_status(:not_found)

      expect(sato.reload.nickname).to eq "さとう"
      expect(sato.instrument_learnings.count).to eq 2
      expect(User.where(id: sato.id)).to exist
    end
  end
end
