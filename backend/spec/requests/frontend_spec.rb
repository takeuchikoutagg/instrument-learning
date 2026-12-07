require "rails_helper"

RSpec.describe "画面の配信（本番用）", type: :request do
  let(:spa_dir) { Pathname(Dir.mktmpdir) }
  let(:index_html) { "<!doctype html><html><body><div id=\"root\"></div></body></html>" }

  before do
    spa_dir.join("index.html").write(index_html)
    stub_const("FrontendController::INDEX_PATH", spa_dir.join("index.html"))
  end

  after { FileUtils.remove_entry(spa_dir) }

  it "画面の URL を直接開くと、ログインしていなくても画面の index.html を返す" do
    [ "/", "/login", "/instruments", "/instruments/3", "/users/8", "/profile" ].each do |path|
      get path
      expect(response).to have_http_status(:ok), path
      expect(response.media_type).to eq "text/html"
      expect(response.body).to eq index_html
    end
  end

  it "条件付きの URL（?dept=1,2）でも画面を返す" do
    # ブラウザと同じく、日本語は %E3%83%9A… の形に変換して送る
    get "/instruments", params: { status: "unlearned", dept: "1,2", q: "ペア" }
    expect(response.body).to eq index_html
  end

  it "新しい版をすぐ反映させるため、キャッシュしないように伝える" do
    get "/instruments"
    expect(response.headers["Cache-Control"]).to include "no-cache"
  end

  it "/api の存在しない URL は、画面ではなく JSON の 404" do
    get "/api/unknown"
    expect(response).to have_http_status(:not_found)
    expect(response.media_type).to eq "application/json"
    expect(json["errors"]["base"]).to eq [ "見つかりませんでした" ]

    post "/api/unknown/path"
    expect(response).to have_http_status(:not_found)
  end

  it "これまでの API はそのまま動く（画面の配信に横取りされない）" do
    get "/api/me"
    expect(response).to have_http_status(:unauthorized)
    expect(response.media_type).to eq "application/json"
  end

  it "ファイル名の付いた URL（/assets/x.js など）は、画面を返さない" do
    get "/assets/missing.js"
    expect(response).to have_http_status(:not_found)
    expect(response.body).not_to eq index_html
  end

  it "動作確認用の /up はそのまま" do
    get "/up"
    expect(response).to have_http_status(:ok)
  end

  it "画面のファイルがまだない（ビルド前の）ときは 404" do
    stub_const("FrontendController::INDEX_PATH", spa_dir.join("none.html"))
    get "/instruments"
    expect(response).to have_http_status(:not_found)
  end
end
