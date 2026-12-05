require "rails_helper"

RSpec.describe "デモで試す API", type: :request do
  let!(:department) { create(:department) }

  before do
    DemoUserCreator::LEARNED_CODES.each { |code| create(:instrument, code: code, in_departments: [ department ]) }
    create(:instrument, code: "cystoscope", in_departments: [ department ])
  end

  def try_demo
    post "/api/demo_session"
  end

  it "デモ用ユーザーを作ってログインし、201 を返す。メールアドレスは返さない" do
    expect { try_demo }.to change { User.kind_demo.count }.by(1)

    expect(response).to have_http_status(:created)
    expect(json.keys).to eq %w[id nickname avatar_url]
    expect(json["nickname"]).to eq "デモユーザー"

    get "/api/me"
    expect(response).to have_http_status(:ok)
    expect(json["nickname"]).to eq "デモユーザー"
  end

  it "最初から8器具が習得済みで、ホームの進捗に反映されている" do
    try_demo
    get "/api/progress"

    expect(json["overall"]).to eq("total" => 9, "learned" => 8, "rate" => 89)
  end

  it "押すたびに別々のデモ用ユーザーになり、操作が混ざらない" do
    try_demo
    first_id = json["id"]
    cystoscope = Instrument.find_by!(code: "cystoscope")
    put "/api/instruments/#{cystoscope.id}/learning"

    try_demo
    second_id = json["id"]
    get "/api/progress"

    expect(second_id).not_to eq first_id
    expect(json["overall"]["learned"]).to eq 8
    expect(User.find(first_id).instrument_learnings.count).to eq 9
  end

  it "押したときに、24時間を過ぎたデモ用ユーザーだけを削除する" do
    old_demo = create(:user, kind: :demo, created_at: 25.hours.ago)
    old_demo.instrument_learnings.create!(instrument: Instrument.first)
    new_demo = create(:user, kind: :demo, created_at: 23.hours.ago)
    old_regular = create(:user, created_at: 3.days.ago)
    old_sample = create(:user, kind: :sample, created_at: 3.days.ago)

    try_demo

    expect(User.exists?(old_demo.id)).to be false
    expect(InstrumentLearning.where(user_id: old_demo.id)).to be_empty
    expect(User.where(id: [ new_demo.id, old_regular.id, old_sample.id ]).count).to eq 3
  end

  it "11回目は 429" do
    10.times do
      try_demo
      expect(response).to have_http_status(:created)
    end

    try_demo
    expect(response).to have_http_status(:too_many_requests)
    expect(json["errors"]["base"]).to eq [ "試す回数が多すぎます。しばらくしてからお試しください" ]
  end

  it "デモ用ユーザーどうしは、みんなの習得状況でお互いが見えない" do
    create(:user, nickname: "通常のユーザー")
    try_demo
    first_id = json["id"]
    try_demo

    get "/api/instruments/#{Instrument.find_by!(code: 'pean').id}"
    everyone = json["everyone"]
    ids = (everyone["learned_users"] + everyone["unlearned_users"]).map { |u| u["id"] }

    expect(everyone["users"]).to eq 2
    expect(ids).not_to include(first_id)
  end
end
