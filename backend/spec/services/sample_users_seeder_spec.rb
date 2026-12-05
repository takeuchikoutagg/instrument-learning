require "rails_helper"

RSpec.describe SampleUsersSeeder do
  let!(:department) { create(:department) }

  before do
    SampleUsersSeeder::USERS.flat_map(&:last).uniq.each do |code|
      create(:instrument, code: code, in_departments: [ department ])
    end
  end

  it "サンプルユーザー9人を、登録の古い順に、プロトタイプと同じ習得状況で入れる" do
    expect(described_class.new.call).to eq []

    samples = User.kind_sample.order(:created_at, :id)
    expect(samples.map(&:nickname)).to eq %w[さとう すずき たかはし たなか いとう わたなべ やまもと なかむら こばやし]
    expect(samples.map { |u| u.instrument_learnings.count }).to eq [ 13, 5, 10, 9, 3, 10, 8, 0, 7 ]
  end

  it "2回実行しても人数も習得状況も増えない。変わった習得状況はそろえ直す" do
    described_class.new.call
    sato = User.find_by!(email: "sample1@example.invalid")
    sato.instrument_learnings.first.destroy
    sato.instrument_learnings.create!(instrument: Instrument.find_by!(code: "cystoscope"))

    expect { described_class.new.call }.not_to change { [ User.count, InstrumentLearning.count ] }
    expect(sato.instrument_learnings.reload.count).to eq 13
    expect(sato.instrument_learnings.joins(:instrument).pluck("instruments.code")).not_to include("cystoscope")
  end

  it "サンプルユーザーではログインできない（パスワードを誰も知らない）" do
    described_class.new.call
    sato = User.find_by!(email: "sample1@example.invalid")

    expect(sato.authenticate("password123")).to be false
    expect(sato).to be_kind_sample
  end

  it "取り込まれていない器具は飛ばして、その code を返す" do
    Instrument.find_by!(code: "pean").destroy

    expect(described_class.new.call).to eq [ "pean" ]
    expect(User.find_by!(email: "sample1@example.invalid").instrument_learnings.count).to eq 12
  end
end
