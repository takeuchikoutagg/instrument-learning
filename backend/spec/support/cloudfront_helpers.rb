# 「CloudFront の後ろで動いている」印（TRUST_CLOUDFRONT_VIEWER_ADDRESS=1。AWS の ECS で渡す）を付けてテストする。
#   describe ..., :behind_cloudfront do ... end
RSpec.configure do |config|
  config.around(:each, :behind_cloudfront) do |example|
    ENV["TRUST_CLOUDFRONT_VIEWER_ADDRESS"] = "1"
    example.run
  ensure
    ENV.delete("TRUST_CLOUDFRONT_VIEWER_ADDRESS")
  end
end
