require "rails_helper"

RSpec.describe "器具・診療科・習得状況の制約", type: :model do
  it "同じ器具と診療科の組み合わせは2回登録できない" do
    department = create(:department)
    instrument = create(:instrument, in_departments: [ department ])

    expect(InstrumentDepartment.new(instrument: instrument, department: department)).not_to be_valid
    expect {
      InstrumentDepartment.insert!({ instrument_id: instrument.id, department_id: department.id })
    }.to raise_error(ActiveRecord::RecordNotUnique)
  end

  it "習得状況はユーザー×器具で1つだけ" do
    learning = create(:instrument_learning)

    expect(InstrumentLearning.new(user: learning.user, instrument: learning.instrument)).not_to be_valid
    expect {
      InstrumentLearning.insert!({ user_id: learning.user_id, instrument_id: learning.instrument_id })
    }.to raise_error(ActiveRecord::RecordNotUnique)
  end

  it "器具の code と診療科の name は重複できない" do
    create(:instrument, code: "pean")
    create(:department, name: "整形外科")

    expect(build(:instrument, code: "pean")).not_to be_valid
    expect(build(:department, name: "整形外科")).not_to be_valid
  end

  it "ユーザーを削除すると、その人の習得状況も消える" do
    learning = create(:instrument_learning)
    expect { learning.user.destroy }.to change(InstrumentLearning, :count).by(-1)
  end
end
