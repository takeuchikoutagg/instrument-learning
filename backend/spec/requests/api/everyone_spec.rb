require "rails_helper"

RSpec.describe "器具詳細のみんなの習得状況", type: :request do
  let!(:department) { create(:department) }
  let!(:pean) { create(:instrument, name: "ペアン鉗子", in_departments: [ department ]) }

  # 登録が古い順：さとう → すずき → たなか → 自分
  let!(:sato) { create(:user, nickname: "さとう", kind: :sample, created_at: 4.days.ago) }
  let!(:suzuki) { create(:user, nickname: "すずき", kind: :sample, created_at: 3.days.ago) }
  let!(:tanaka) { create(:user, nickname: "たなか", created_at: 2.days.ago) }
  let!(:me_user) { create(:user, nickname: "わたし", created_at: 1.day.ago) }

  def everyone(params = {})
    get "/api/instruments/#{pean.id}", params: params
    expect(response).to have_http_status(:ok)
    json["everyone"]
  end

  def names(list) = list.map { |u| u["nickname"] }

  before do
    sato.instrument_learnings.create!(instrument: pean)
    tanaka.instrument_learnings.create!(instrument: pean)
  end

  context "通常のユーザーとしてログイン" do
    before { sign_in me_user }

    it "自分を含めた全員のうち、何人が習得済みかと率を返す" do
      expect(everyone).to include("users" => 4, "learned" => 2, "rate" => 50)
    end

    it "一覧は登録が古い順で、自分には me: true が付く" do
      me_user.instrument_learnings.create!(instrument: pean)
      result = everyone

      expect(names(result["learned_users"])).to eq %w[さとう たなか わたし]
      expect(names(result["unlearned_users"])).to eq %w[すずき]
      expect(result["learned_users"].last).to eq("id" => me_user.id, "nickname" => "わたし", "avatar_url" => nil, "me" => true)
      expect(result["learned_users"].first["me"]).to be false
    end

    it "メールアドレスはどこにも含まれない" do
      get "/api/instruments/#{pean.id}"
      [ sato, suzuki, tanaka, me_user ].each { |u| expect(response.body).not_to include(u.email) }
    end

    it "自分以外のデモ用ユーザーは、人数にも一覧にも入らない" do
      demo = create(:user, nickname: "デモユーザー", kind: :demo)
      demo.instrument_learnings.create!(instrument: pean)
      result = everyone

      expect(result).to include("users" => 4, "learned" => 2)
      expect(names(result["learned_users"] + result["unlearned_users"])).not_to include("デモユーザー")
    end
  end

  it "自分がデモ用ユーザーなら、自分は入る（ほかのデモ用ユーザーは入らない）" do
    create(:user, nickname: "ほかのデモ", kind: :demo)
    demo_me = create(:user, nickname: "デモユーザー", kind: :demo)
    sign_in demo_me
    result = everyone

    expect(result["users"]).to eq 5
    expect(names(result["unlearned_users"])).to eq %w[すずき わたし デモユーザー]
  end

  context "20人を超えるとき" do
    before do
      25.times { |n| create(:user, nickname: "追加#{n + 1}", created_at: 1.hour.ago + n.seconds) }
      sign_in me_user
    end

    it "それぞれ最初の20人だけを返し、残りの人数を more_* で返す" do
      result = everyone

      expect(result["unlearned_users"].size).to eq 20
      expect(result["more_unlearned"]).to eq 27 - 20
      expect(result["learned_users"].size).to eq 2
      expect(result["more_learned"]).to eq 0
    end

    it "all_users=true なら全員を返す" do
      result = everyone(all_users: "true")

      expect(result["unlearned_users"].size).to eq 27
      expect(result["more_unlearned"]).to eq 0
      expect(result["users"]).to eq 29
    end
  end
end
