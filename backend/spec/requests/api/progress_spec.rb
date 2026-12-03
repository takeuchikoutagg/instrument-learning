require "rails_helper"

RSpec.describe "進捗 API", type: :request do
  let(:user) { create(:user) }
  let!(:ortho) { create(:department, name: "整形外科", position: 1) }
  let!(:gastro) { create(:department, name: "消化器外科", position: 2) }
  let!(:other) { create(:department, name: "その他", position: 99) }

  # ペアン鉗子は3つの診療科に所属する共通器具
  let!(:pean) { create(:instrument, name: "ペアン鉗子", in_departments: [ ortho, gastro, other ]) }
  let!(:kocher) { create(:instrument, name: "コッヘル鉗子", in_departments: [ ortho, gastro ]) }
  let!(:hammer) { create(:instrument, name: "外科用ハンマー", in_departments: [ ortho ]) }

  def departments_by_name
    json["departments"].index_by { |d| d["name"] }
  end

  it "ログインしていなければ 401" do
    get "/api/progress"
    expect(response).to have_http_status(:unauthorized)
  end

  context "ログイン中" do
    before { sign_in user }

    it "何も習得していなければ、すべて0" do
      get "/api/progress"

      expect(response).to have_http_status(:ok)
      expect(json["overall"]).to eq("total" => 3, "learned" => 0, "rate" => 0)
    end

    it "共通器具を習得すると、全体では1つ、所属する各診療科で1つずつ数える" do
      user.instrument_learnings.create!(instrument: pean)
      get "/api/progress"

      expect(json["overall"]).to eq("total" => 3, "learned" => 1, "rate" => 33)
      expect(departments_by_name["整形外科"]).to include("total" => 3, "learned" => 1, "rate" => 33)
      expect(departments_by_name["消化器外科"]).to include("total" => 2, "learned" => 1, "rate" => 50)
      expect(departments_by_name["その他"]).to include("total" => 1, "learned" => 1, "rate" => 100)
    end

    it "習得率は四捨五入する（2 / 3 → 67）" do
      user.instrument_learnings.create!(instrument: pean)
      user.instrument_learnings.create!(instrument: kocher)
      get "/api/progress"

      expect(json["overall"]).to include("learned" => 2, "rate" => 67)
    end

    it "診療科は表示順に並び、器具が0件の診療科は率0" do
      create(:department, name: "脳神経外科", position: 4)
      get "/api/progress"

      expect(json["departments"].map { |d| d["name"] }).to eq %w[整形外科 消化器外科 脳神経外科 その他]
      expect(departments_by_name["脳神経外科"]).to include("total" => 0, "learned" => 0, "rate" => 0)
    end

    it "他のユーザーの習得状況は数えない" do
      create(:user).instrument_learnings.create!(instrument: hammer)
      get "/api/progress"

      expect(json["overall"]["learned"]).to eq 0
      expect(departments_by_name["整形外科"]["learned"]).to eq 0
    end
  end

  it "器具が1件もなければ全体の率は0" do
    Instrument.destroy_all
    sign_in user
    get "/api/progress"

    expect(json["overall"]).to eq("total" => 0, "learned" => 0, "rate" => 0)
  end
end
