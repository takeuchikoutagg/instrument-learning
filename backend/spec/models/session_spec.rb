require "rails_helper"

RSpec.describe Session, type: :model do
  it "作ってから2週間たつと無効になる" do
    freeze_time
    session = create(:user).sessions.create!

    travel 2.weeks - 1.minute
    expect(session).not_to be_expired

    travel 1.minute
    expect(session).to be_expired
  end
end
