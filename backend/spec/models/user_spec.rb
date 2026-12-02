require "rails_helper"

RSpec.describe User, type: :model do
  describe "メールアドレス" do
    it "前後の空白を除き、小文字にして保存する" do
      user = create(:user, email: "  Tanaka@Example.COM ")
      expect(user.reload.email).to eq "tanaka@example.com"
    end

    it "大文字・小文字が違うだけのメールアドレスは登録できない" do
      create(:user, email: "tanaka@example.com")
      user = build(:user, email: "TANAKA@example.com")
      expect(user).not_to be_valid
      expect(user.errors[:email]).to be_present
    end

    it "形式が正しくないと登録できない" do
      expect(build(:user, email: "tanaka")).not_to be_valid
    end

    it "空では登録できない" do
      expect(build(:user, email: "")).not_to be_valid
    end
  end

  describe "パスワード" do
    it "8文字と72文字は登録できる" do
      expect(build(:user, password: "a" * 8)).to be_valid
      expect(build(:user, password: "a" * 72)).to be_valid
    end

    it "7文字と73文字は登録できない" do
      expect(build(:user, password: "a" * 7)).not_to be_valid
      expect(build(:user, password: "a" * 73)).not_to be_valid
    end

    it "パスワードは暗号化して保存する" do
      user = create(:user, password: "password123")
      expect(user.password_digest).not_to eq "password123"
      expect(user.authenticate("password123")).to eq user
    end
  end

  describe "ニックネーム" do
    it "1文字と20文字は登録できる" do
      expect(build(:user, nickname: "あ")).to be_valid
      expect(build(:user, nickname: "あ" * 20)).to be_valid
    end

    it "空と21文字は登録できない" do
      expect(build(:user, nickname: "")).not_to be_valid
      expect(build(:user, nickname: "あ" * 21)).not_to be_valid
    end

    it "空白だけは登録できない" do
      expect(build(:user, nickname: "   ")).not_to be_valid
    end

    it "他のユーザーと同じでも登録できる" do
      create(:user, nickname: "たなか")
      expect(build(:user, nickname: "たなか")).to be_valid
    end

    it "エラーメッセージは日本語" do
      user = build(:user, nickname: "あ" * 21)
      user.valid?
      expect(user.errors[:nickname]).to include "は20文字以内で入力してください"
    end
  end

  describe "種類" do
    it "初期値は通常のユーザー" do
      expect(create(:user)).to be_kind_regular
    end

    it "決められた種類以外は登録できない" do
      expect(build(:user, kind: "admin")).not_to be_valid
    end
  end
end
