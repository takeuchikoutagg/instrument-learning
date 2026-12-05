require "rails_helper"

RSpec.describe "デモ用ユーザーの24時間", type: :request do
  it "作ってから24時間を過ぎて使おうとすると、401 になり、そのユーザーは削除される" do
    post "/api/demo_session"
    demo_id = json["id"]

    travel 23.hours
    get "/api/me"
    expect(response).to have_http_status(:ok)

    travel 1.hour + 1.second
    expect { get "/api/me" }.to change(User, :count).by(-1)
    expect(response).to have_http_status(:unauthorized)
    expect(User.exists?(demo_id)).to be false
  end

  it "通常のユーザーは24時間を過ぎても使える" do
    user = create(:user)
    sign_in user

    travel 25.hours
    get "/api/me"
    expect(response).to have_http_status(:ok)
  end
end
