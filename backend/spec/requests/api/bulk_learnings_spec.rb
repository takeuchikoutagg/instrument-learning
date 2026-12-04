require "rails_helper"

RSpec.describe "習得状況のまとめて変更 API", type: :request do
  let(:user) { create(:user) }
  let(:other_user) { create(:user) }
  let!(:department) { create(:department) }
  let!(:pean) { create(:instrument, in_departments: [ department ]) }
  let!(:kocher) { create(:instrument, in_departments: [ department ]) }
  let!(:mosquito) { create(:instrument, in_departments: [ department ]) }

  def save(changes, **extra)
    patch "/api/learnings", params: { changes: changes, **extra }, as: :json
  end

  def learned_ids(u = user) = u.instrument_learnings.reload.pluck(:instrument_id).sort

  it "ログインしていなければ 401 で、何も変わらない" do
    expect { save([ { instrument_id: pean.id, learned: true } ]) }.not_to change(InstrumentLearning, :count)
    expect(response).to have_http_status(:unauthorized)
  end

  context "ログイン中" do
    before do
      sign_in user
      user.instrument_learnings.create!(instrument: mosquito)
    end

    it "習得済みと未習得をまとめて変えて 204 を返す" do
      save([
        { instrument_id: pean.id, learned: true },
        { instrument_id: kocher.id, learned: true },
        { instrument_id: mosquito.id, learned: false }
      ])

      expect(response).to have_http_status(:no_content)
      expect(learned_ids).to eq [ pean.id, kocher.id ].sort
    end

    it "すでにその状態の器具が含まれていてもエラーにしない" do
      save([ { instrument_id: mosquito.id, learned: true }, { instrument_id: pean.id, learned: false } ])

      expect(response).to have_http_status(:no_content)
      expect(learned_ids).to eq [ mosquito.id ]
    end

    it "存在しない器具が1つでも含まれていたら 422 で、ほかの変更も含めて何も変えない" do
      save([ { instrument_id: pean.id, learned: true }, { instrument_id: mosquito.id, learned: false }, { instrument_id: 0, learned: true } ])

      expect(response).to have_http_status(:unprocessable_content)
      expect(json["errors"]["changes"]).to eq [ "存在しない器具が含まれています" ]
      expect(learned_ids).to eq [ mosquito.id ]
    end

    it "user_id を送っても、他人の習得状況は変わらず、自分の分だけが変わる" do
      other_user.instrument_learnings.create!(instrument: mosquito)
      save([ { instrument_id: pean.id, learned: true }, { instrument_id: mosquito.id, learned: false } ], user_id: other_user.id)

      expect(learned_ids).to eq [ pean.id ]
      expect(learned_ids(other_user)).to eq [ mosquito.id ]
    end

    it "保存後、ホームの進捗に反映される" do
      save([ { instrument_id: pean.id, learned: true }, { instrument_id: kocher.id, learned: true } ])
      get "/api/progress"

      expect(json["overall"]).to eq("total" => 3, "learned" => 3, "rate" => 100)
    end

    describe "おかしな内容は 422 で、何も変えない" do
      it "変更が空" do
        save([])
        expect(response).to have_http_status(:unprocessable_content)
      end

      it "changes がない" do
        patch "/api/learnings", params: {}, as: :json
        expect(response).to have_http_status(:unprocessable_content)
      end

      it "learned が true / false ではない" do
        save([ { instrument_id: pean.id, learned: "yes" } ])
        expect(response).to have_http_status(:unprocessable_content)
        expect(learned_ids).to eq [ mosquito.id ]
      end

      it "同じ器具が2回含まれている" do
        save([ { instrument_id: pean.id, learned: true }, { instrument_id: pean.id, learned: false } ])
        expect(response).to have_http_status(:unprocessable_content)
        expect(json["errors"]["changes"]).to eq [ "同じ器具が2回含まれています" ]
      end

      it "1,000件を超える" do
        changes = Array.new(1001) { |n| { instrument_id: n + 1, learned: true } }
        save(changes)

        expect(response).to have_http_status(:unprocessable_content)
        expect(json["errors"]["changes"]).to eq [ "一度に保存できるのは1000件までです" ]
      end
    end
  end
end
