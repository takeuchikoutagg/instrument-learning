require "rails_helper"

RSpec.describe "習得状況の切り替え API", type: :request do
  let(:user) { create(:user) }
  let(:other_user) { create(:user) }
  let!(:department) { create(:department) }
  let!(:pean) { create(:instrument, in_departments: [ department ]) }
  let!(:kocher) { create(:instrument, in_departments: [ department ]) }

  def path(instrument) = "/api/instruments/#{instrument.id}/learning"

  it "ログインしていなければ 401 で、何も変わらない" do
    expect { put path(pean) }.not_to change(InstrumentLearning, :count)
    expect(response).to have_http_status(:unauthorized)

    delete path(pean)
    expect(response).to have_http_status(:unauthorized)
  end

  context "ログイン中" do
    before { sign_in user }

    describe "PUT（習得済みにする）" do
      it "自分の習得状況を習得済みにして 204 を返す" do
        put path(pean)

        expect(response).to have_http_status(:no_content)
        expect(user.instrument_learnings.pluck(:instrument_id)).to eq [ pean.id ]
      end

      it "2回送っても1行だけ（エラーにならない）" do
        put path(pean)
        expect { put path(pean) }.not_to change(InstrumentLearning, :count)
        expect(response).to have_http_status(:no_content)
      end

      it "user_id を送っても、他人の習得状況は変わらず、自分の分だけが変わる" do
        put path(pean), params: { user_id: other_user.id }, as: :json

        expect(other_user.instrument_learnings).to be_empty
        expect(user.instrument_learnings.pluck(:instrument_id)).to eq [ pean.id ]
      end

      it "存在しない器具は 404" do
        put "/api/instruments/0/learning"
        expect(response).to have_http_status(:not_found)
      end

      it "ホームの進捗に反映される" do
        put path(pean)
        get "/api/progress"

        expect(json["overall"]).to eq("total" => 2, "learned" => 1, "rate" => 50)
      end
    end

    describe "DELETE（未習得に戻す）" do
      before do
        user.instrument_learnings.create!(instrument: pean)
        other_user.instrument_learnings.create!(instrument: pean)
      end

      it "自分の習得状況だけを未習得に戻して 204 を返す" do
        delete path(pean)

        expect(response).to have_http_status(:no_content)
        expect(user.instrument_learnings.reload).to be_empty
        expect(other_user.instrument_learnings.reload.pluck(:instrument_id)).to eq [ pean.id ]
      end

      it "未習得の器具に送ってもエラーにならない" do
        delete path(kocher)
        expect(response).to have_http_status(:no_content)
      end

      it "user_id を送っても、他人の習得状況は消えない" do
        delete path(pean), params: { user_id: other_user.id }, as: :json

        expect(other_user.instrument_learnings.count).to eq 1
        expect(user.instrument_learnings.reload).to be_empty
      end
    end
  end
end
