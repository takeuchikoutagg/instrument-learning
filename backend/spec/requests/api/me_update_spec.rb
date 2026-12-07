require "rails_helper"

RSpec.describe "プロフィールの変更 API", type: :request do
  let(:user) { create(:user, nickname: "たなか") }

  def upload(name, type) = fixture_file_upload(name, type)

  def update_me(params)
    patch "/api/me", params: params
  end

  def avatar_image(u = user)
    blob = u.reload.avatar.blob
    blob.open { |file| Vips::Image.new_from_file(file.path) }.then { |img| [ img.width, img.height, blob.content_type ] }
  end

  # 作り直した画像の色の平均（赤・緑・青）
  def avatar_color(u = user)
    u.reload.avatar.blob.open { |file| Vips::Image.new_from_file(file.path).bandsplit.first(3).map { |band| band.avg.round } }
  end

  it "ログインしていなければ 401" do
    update_me(nickname: "すずき")
    expect(response).to have_http_status(:unauthorized)
    expect(user.reload.nickname).to eq "たなか"
  end

  context "ログイン中" do
    before { sign_in user }

    describe "ニックネーム" do
      it "変えられる。返す形は /api/me と同じで、メールアドレスは返さない" do
        update_me(nickname: "  すずき ")

        expect(response).to have_http_status(:ok)
        expect(json).to eq("id" => user.id, "nickname" => "すずき", "avatar_url" => nil)
        expect(user.reload.nickname).to eq "すずき"
      end

      it "空と21文字は 422 で、変わらない" do
        update_me(nickname: "")
        expect(response).to have_http_status(:unprocessable_content)
        expect(json["errors"]["nickname"]).to include "を入力してください"

        update_me(nickname: "あ" * 21)
        expect(response).to have_http_status(:unprocessable_content)
        expect(user.reload.nickname).to eq "たなか"
      end
    end

    describe "プロフィール画像" do
      it "横長の PNG は、中央を切り抜いた 256×256 の WebP になる" do
        update_me(avatar: upload("avatar_wide.png", "image/png"))

        expect(response).to have_http_status(:ok)
        expect(json["avatar_url"]).to start_with("/rails/active_storage/")
        expect(avatar_image).to eq [ 256, 256, "image/webp" ]
      end

      it "作り直しても色は変わらない（元の画像は一色の青緑：赤15・緑118・青110）" do
        update_me(avatar: upload("avatar_wide.png", "image/png"))

        avatar_color.zip([ 15, 118, 110 ]).each { |got, want| expect(got).to be_within(3).of(want) }
      end

      it "縦長の JPEG と WebP も受け付ける" do
        update_me(avatar: upload("avatar_tall.jpg", "image/jpeg"))
        expect(avatar_image).to eq [ 256, 256, "image/webp" ]

        update_me(avatar: upload("avatar_square.webp", "image/webp"))
        expect(avatar_image).to eq [ 256, 256, "image/webp" ]
      end

      it "名前だけ .png で中身が画像でないファイルは 422（送られた種類ではなく中身で判定する）" do
        update_me(avatar: upload("not_an_image.png", "image/png"))

        expect(response).to have_http_status(:unprocessable_content)
        expect(json["errors"]["avatar"]).to eq [ "は JPEG／PNG／WebP の画像を選んでください" ]
        expect(user.reload.avatar).not_to be_attached
      end

      it "5MB を超えると 422" do
        big = Tempfile.new([ "big", ".png" ])
        big.binmode
        big.write(File.binread(Rails.root.join("spec/fixtures/files/avatar_wide.png")))
        big.write("\0" * (5.megabytes + 1))
        big.rewind
        update_me(avatar: Rack::Test::UploadedFile.new(big.path, "image/png"))

        expect(response).to have_http_status(:unprocessable_content)
        expect(json["errors"]["avatar"]).to eq [ "は5MB以下の画像を選んでください" ]
      ensure
        big&.close!
      end

      it "ニックネームと画像の両方に誤りがあれば、両方のエラーを返し、どちらも変えない" do
        update_me(nickname: "", avatar: upload("not_an_image.png", "image/png"))

        expect(json["errors"].keys).to contain_exactly("nickname", "avatar")
        expect(user.reload.nickname).to eq "たなか"
      end

      it "画像を変えると、古い画像は消える" do
        update_me(avatar: upload("avatar_wide.png", "image/png"))
        old_blob_id = user.reload.avatar.blob.id

        update_me(avatar: upload("avatar_square.webp", "image/webp"))

        expect(ActiveStorage::Blob.exists?(old_blob_id)).to be false
        expect(ActiveStorage::Blob.count).to eq 1
      end

      it "remove_avatar=true で削除できる" do
        update_me(avatar: upload("avatar_wide.png", "image/png"))
        update_me(remove_avatar: "true")

        expect(json["avatar_url"]).to be_nil
        expect(user.reload.avatar).not_to be_attached
        expect(ActiveStorage::Blob.count).to eq 0
      end
    end

    it "user_id を送っても、他人のプロフィールは変わらず、自分だけが変わる" do
      other = create(:user, nickname: "さとう")
      update_me(user_id: other.id, nickname: "のっとり", avatar: upload("avatar_wide.png", "image/png"))

      expect(other.reload.nickname).to eq "さとう"
      expect(other.avatar).not_to be_attached
      expect(user.reload.nickname).to eq "のっとり"
    end

    it "設定した画像は、みんなの習得状況と他のユーザーのホームにも出る" do
      update_me(avatar: upload("avatar_wide.png", "image/png"))
      url = json["avatar_url"]
      instrument = create(:instrument, in_departments: [ create(:department) ])

      get "/api/instruments/#{instrument.id}"
      expect(json["everyone"]["unlearned_users"].first["avatar_url"]).to eq url

      viewer = create(:user)
      sign_in viewer
      get "/api/users/#{user.id}"
      expect(json["avatar_url"]).to eq url
    end
  end
end
