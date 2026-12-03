require "rails_helper"

RSpec.describe "器具一覧 API", type: :request do
  let(:user) { create(:user) }
  let!(:ortho) { create(:department, name: "整形外科", position: 1) }
  let!(:gastro) { create(:department, name: "消化器外科", position: 2) }
  let!(:other) { create(:department, name: "その他", position: 99) }

  # ペアン鉗子は3つの診療科に、コッヘル鉗子は2つの診療科に所属する共通器具
  let!(:pean) { create(:instrument, name: "ペアン鉗子", in_departments: [ other, gastro, ortho ]) }
  let!(:kocher) { create(:instrument, name: "コッヘル鉗子", in_departments: [ ortho, gastro ]) }
  let!(:hammer) { create(:instrument, name: "外科用ハンマー", in_departments: [ ortho ]) }
  let!(:allis) { create(:instrument, name: "アリス鉗子", in_departments: [ gastro ]) }
  let!(:scalpel) { create(:instrument, name: "メス（円刃）", in_departments: [ other ]) }

  def names
    json["instruments"].map { |i| i["name"] }
  end

  def get_list(params = {})
    get "/api/instruments", params: params
    expect(response).to have_http_status(:ok)
  end

  it "ログインしていなければ 401" do
    get "/api/instruments"
    expect(response).to have_http_status(:unauthorized)
  end

  context "ログイン中" do
    before do
      sign_in user
      user.instrument_learnings.create!(instrument: pean)
      user.instrument_learnings.create!(instrument: hammer)
    end

    it "条件がなければ全器具を ID 順に返し、共通器具は1回だけ" do
      get_list

      expect(names).to eq %w[ペアン鉗子 コッヘル鉗子 外科用ハンマー アリス鉗子 メス（円刃）]
      expect(json["total"]).to eq 5
      expect(json["next_cursor"]).to be_nil
    end

    it "カードの形：写真がなければ image_url は null。診療科は表示順。自分の習得状況" do
      get_list

      expect(json["instruments"].first).to eq(
        "id" => pean.id, "name" => "ペアン鉗子", "image_url" => nil,
        "departments" => [
          { "id" => ortho.id, "name" => "整形外科" },
          { "id" => gastro.id, "name" => "消化器外科" },
          { "id" => other.id, "name" => "その他" }
        ],
        "learned" => true
      )
      expect(json["instruments"].second["learned"]).to be false
    end

    describe "器具名の検索" do
      it "部分一致で探す（「ペア」で「ペアン鉗子」）" do
        get_list(q: "ペア")
        expect(names).to eq [ "ペアン鉗子" ]
      end

      it "前後の空白は無視する" do
        get_list(q: "  鉗子 ")
        expect(names).to eq %w[ペアン鉗子 コッヘル鉗子 アリス鉗子]
      end

      it "% や _ は普通の文字として探す（全件にならない）" do
        get_list(q: "%")
        expect(names).to be_empty
        get_list(q: "_")
        expect(names).to be_empty
      end
    end

    describe "習得状況の絞り込み" do
      it "習得済みは、自分が覚えた器具だけ" do
        get_list(status: "learned")
        expect(names).to eq %w[ペアン鉗子 外科用ハンマー]
      end

      it "未習得は、自分がまだ覚えていない器具だけ" do
        get_list(status: "unlearned")
        expect(names).to eq %w[コッヘル鉗子 アリス鉗子 メス（円刃）]
      end

      it "他のユーザーの習得状況は関係ない" do
        create(:user).instrument_learnings.create!(instrument: allis)

        get_list(status: "learned")
        expect(names).not_to include("アリス鉗子")
        get_list(status: "unlearned")
        expect(names).to include("アリス鉗子")
      end
    end

    describe "診療科の絞り込み" do
      it "1つ選ぶと、その診療科の器具だけ" do
        get_list(department_ids: [ ortho.id ])
        expect(names).to eq %w[ペアン鉗子 コッヘル鉗子 外科用ハンマー]
      end

      it "複数選ぶと、いずれかに所属する器具。両方に所属する器具も1回だけ" do
        get_list(department_ids: [ ortho.id, gastro.id ])

        expect(names).to eq %w[ペアン鉗子 コッヘル鉗子 外科用ハンマー アリス鉗子]
        expect(json["total"]).to eq 4
      end
    end

    it "3つの条件を組み合わせられる（整形外科＋消化器外科、未習得、「鉗子」）" do
      get_list(department_ids: [ ortho.id, gastro.id ], status: "unlearned", q: "鉗子")
      expect(names).to eq %w[コッヘル鉗子 アリス鉗子]
    end

    it "おかしな値はエラーにせず無視する" do
      get_list(status: "everything", department_ids: [ "abc", "" ], after: "x")

      expect(names.size).to eq 5
    end

    it "存在しない診療科だけを選ぶと0件" do
      get_list(department_ids: [ 0 ])
      expect(json).to include("instruments" => [], "total" => 0, "next_cursor" => nil)
    end
  end

  describe "無限スクロール（30件ずつ）" do
    before do
      sign_in user
      30.times { |n| create(:instrument, name: "追加の鉗子#{n + 1}", in_departments: [ other ]) }
    end

    it "1回目は30件と続きの目印、after を付けた2回目は残りを返す。total は全体の数" do
      get_list
      first = json
      expect(first["instruments"].size).to eq 30
      expect(first["total"]).to eq 35
      expect(first["next_cursor"]).to eq first["instruments"].last["id"]

      get_list(after: first["next_cursor"])
      second = json
      expect(second["instruments"].size).to eq 5
      expect(second["total"]).to eq 35
      expect(second["next_cursor"]).to be_nil

      all_ids = (first["instruments"] + second["instruments"]).map { |i| i["id"] }
      expect(all_ids).to eq Instrument.order(:id).ids
    end

    it "絞り込みと組み合わせても、重複・抜けがない" do
      get_list(department_ids: [ other.id, gastro.id ], q: "鉗子")
      first = json
      get_list(department_ids: [ other.id, gastro.id ], q: "鉗子", after: first["next_cursor"])
      second = json

      ids = (first["instruments"] + second["instruments"]).map { |i| i["id"] }
      expected = [ pean, kocher, allis ].map(&:id) + Instrument.where("name LIKE ?", "追加の鉗子%").ids
      expect(ids).to eq expected.sort
      expect(first["total"]).to eq 33
    end
  end
end
