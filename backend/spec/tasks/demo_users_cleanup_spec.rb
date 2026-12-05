require "rails_helper"
require "rake"

RSpec.describe "bin/rails demo_users:cleanup" do
  before(:all) { Rails.application.load_tasks if Rake::Task.tasks.empty? }

  it "24時間を過ぎたデモ用ユーザーだけを削除する" do
    old_demo = create(:user, kind: :demo, created_at: 25.hours.ago)
    new_demo = create(:user, kind: :demo, created_at: 1.hour.ago)
    regular = create(:user, created_at: 3.days.ago)

    expect { Rake::Task["demo_users:cleanup"].execute }.to output("デモ用ユーザーを1人削除しました\n").to_stdout

    expect(User.exists?(old_demo.id)).to be false
    expect(User.where(id: [ new_demo.id, regular.id ]).count).to eq 2
  end

  it "デモ用ユーザー以外は削除しない" do
    expect { DemoUserCleaner.new.delete(create(:user)) }.to raise_error(ArgumentError)
  end
end
