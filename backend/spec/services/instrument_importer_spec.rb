require "rails_helper"

RSpec.describe InstrumentImporter do
  let(:dir) { Pathname(Dir.mktmpdir) }

  after { FileUtils.remove_entry(dir) }

  def write_csv(departments:, instruments:)
    dir.join("departments.csv").write("name,position\n#{departments}")
    dir.join("instruments.csv").write("code,name,departments,image,image_author,image_license,image_source_url\n#{instruments}")
  end

  def import
    described_class.new(dir: dir).call
  end

  let(:departments_csv) { "整形外科,1\n消化器外科,2\nその他,99\n" }

  before do
    write_csv(departments: departments_csv, instruments: <<~CSV)
      pean,ペアン鉗子,消化器外科;その他,,,,
      kocher,コッヘル鉗子,整形外科;消化器外科,,,,
    CSV
  end

  it "診療科と器具を取り込み、件数を返す" do
    result = import

    expect(result.to_s).to eq "診療科：追加3件・更新0件、器具：追加2件・更新0件"
    expect(Department.ordered.pluck(:name)).to eq %w[整形外科 消化器外科 その他]
    expect(Instrument.find_by!(code: "pean").departments.pluck(:name)).to contain_exactly("消化器外科", "その他")
  end

  it "何度実行しても同じ結果になる" do
    import
    expect { @result = import }.not_to change { [ Department.count, Instrument.count, InstrumentDepartment.count ] }
    expect(@result.to_s).to eq "診療科：追加0件・更新0件、器具：追加0件・更新0件"
  end

  it "code が同じ器具は、名前と診療科の紐づけを更新する" do
    import
    pean = Instrument.find_by!(code: "pean")

    write_csv(departments: departments_csv, instruments: <<~CSV)
      pean,ペアン鉗子（直）,整形外科,,,,
      kocher,コッヘル鉗子,整形外科;消化器外科,,,,
    CSV
    result = import

    expect(result.instruments_updated).to eq 1
    expect(pean.reload.name).to eq "ペアン鉗子（直）"
    expect(pean.departments.pluck(:name)).to eq [ "整形外科" ]
  end

  it "取り込み直しても習得状況は残り、新しい器具は未習得になる" do
    import
    user = create(:user)
    user.instrument_learnings.create!(instrument: Instrument.find_by!(code: "pean"))

    write_csv(departments: departments_csv, instruments: <<~CSV)
      pean,ペアン鉗子,消化器外科;その他,,,,
      kocher,コッヘル鉗子,整形外科;消化器外科,,,,
      mosquito,モスキート鉗子,消化器外科,,,,
    CSV
    import

    expect(user.instrument_learnings.map { |l| l.instrument.code }).to eq [ "pean" ]
    expect(Instrument.find_by!(code: "mosquito").instrument_learnings).to be_empty
  end

  it "CSV から消した器具は削除しない" do
    import
    write_csv(departments: departments_csv, instruments: "pean,ペアン鉗子,消化器外科,,,,\n")

    expect { import }.not_to change(Instrument, :count)
    expect(Instrument.find_by(code: "kocher")).to be_present
  end

  it "診療科の表示順を更新できる" do
    import
    write_csv(departments: "整形外科,5\n消化器外科,2\nその他,99\n", instruments: "pean,ペアン鉗子,消化器外科,,,,\n")
    import

    expect(Department.ordered.pluck(:name)).to eq %w[消化器外科 整形外科 その他]
  end

  it "写真のクレジットを保存し、写真のファイルを添付する" do
    dir.join("images").mkpath
    FileUtils.cp(Rails.root.join("spec/fixtures/files/sample.png"), dir.join("images/pean.png"))
    write_csv(departments: departments_csv, instruments: "pean,ペアン鉗子,その他,pean.png,作者名,CC BY 4.0,https://example.com/pean\n")

    import
    pean = Instrument.find_by!(code: "pean")
    expect(pean.image).to be_attached
    expect([ pean.image_author, pean.image_license, pean.image_source_url ]).to eq [ "作者名", "CC BY 4.0", "https://example.com/pean" ]

    expect { import }.not_to change(ActiveStorage::Blob, :count)
  end

  context "CSV に誤りがあるとき" do
    it "知らない診療科名なら、行番号つきのエラーで止まり、何も変えない" do
      write_csv(departments: departments_csv, instruments: <<~CSV)
        pean,ペアン鉗子,消化器外科,,,,
        kocher,コッヘル鉗子,整形外科;整型外科,,,,
      CSV

      expect { import }.to raise_error(InstrumentImporter::Error, /instruments\.csv 3行目.*整型外科/)
      expect(Instrument.count).to eq 0
      expect(Department.count).to eq 0
    end

    it "写真のファイルがなければエラー" do
      write_csv(departments: departments_csv, instruments: "pean,ペアン鉗子,その他,nothing.png,,,\n")
      expect { import }.to raise_error(InstrumentImporter::Error, /nothing\.png/)
    end

    it "position が整数でなければエラー" do
      write_csv(departments: "整形外科,first\n", instruments: "")
      expect { import }.to raise_error(InstrumentImporter::Error, /departments\.csv 2行目/)
    end
  end
end
