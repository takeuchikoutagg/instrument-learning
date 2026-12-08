require "rails_helper"

RSpec.describe ClientIp do
  # 通信元が 10.0.0.1（ALB などの中継）に見える通信を作る
  def request_with(header = nil)
    env = { "REMOTE_ADDR" => "10.0.0.1" }
    env["HTTP_CLOUDFRONT_VIEWER_ADDRESS"] = header if header
    ActionDispatch::TestRequest.create(env)
  end

  context "CloudFront の後ろで動いているとき（印あり）", :behind_cloudfront do
    it "IPv4 の「住所:ポート番号」から住所を取り出す" do
      expect(described_class.of(request_with("203.0.113.5:443"))).to eq "203.0.113.5"
    end

    it "IPv6 の住所も取り出す" do
      expect(described_class.of(request_with("2001:db8::1:46532"))).to eq "2001:db8::1"
    end

    it "ヘッダーがなければ、今までどおりの住所を使う" do
      expect(described_class.of(request_with)).to eq "10.0.0.1"
    end

    it "形がおかしいヘッダーは無視して、今までどおりの住所を使う" do
      [ "not-an-ip:443", "203.0.113.0/24:443", "203.0.113.5", ":443", "" ].each do |header|
        expect(described_class.of(request_with(header))).to eq("10.0.0.1"), "#{header.inspect} を無視していない"
      end
    end
  end

  context "印がないとき（手元の開発環境など）" do
    it "ヘッダーは偽物かもしれないので使わない" do
      expect(described_class.of(request_with("203.0.113.5:443"))).to eq "10.0.0.1"
    end
  end
end
