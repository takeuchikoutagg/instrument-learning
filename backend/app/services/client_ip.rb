require "ipaddr"

# 通信元の住所（IP アドレス）を決める。ログイン・「デモで試す」の回数制限と、ログイン記録に使う。
#
# AWS では通信が CloudFront → ALB を通ってから届くので、request.remote_ip は CloudFront の住所になる
# （別々の人が同じ人として数えられてしまう）。CloudFront は本当の通信元を
# CloudFront-Viewer-Address ヘッダー（例：203.0.113.5:443）に書いて渡すので、それを読む。
#
# このヘッダーはブラウザからも偽って送れる。信じてよいのは CloudFront が書き直したものだけなので、
# 「CloudFront の後ろで動いている」印（環境変数 TRUST_CLOUDFRONT_VIEWER_ADDRESS=1。infra/ecs.tf）が
# あるときだけ読む。AWS では合言葉のない通信は ALB で断られるので、Rails に届くのは CloudFront を通った通信だけ。
class ClientIp
  HEADER = "CloudFront-Viewer-Address".freeze

  def self.of(request)
    new(request).to_s
  end

  def initialize(request)
    @request = request
  end

  # 印があって、ヘッダーの形が正しければその住所。それ以外は今までどおり request.remote_ip
  def to_s
    (trust_cloudfront? && viewer_address) || @request.remote_ip
  end

  private

  def trust_cloudfront?
    ENV["TRUST_CLOUDFRONT_VIEWER_ADDRESS"] == "1"
  end

  # 「住所:ポート番号」から住所を取り出す。IPv6（2001:db8::1:443）も最後の「:」で分ける
  def viewer_address
    address = @request.headers[HEADER].to_s.rpartition(":").first
    return nil if address.empty? || address.include?("/") # 「1.2.3.0/24」のような範囲の書き方は受け付けない

    IPAddr.new(address).to_s
  rescue IPAddr::Error
    nil
  end
end
