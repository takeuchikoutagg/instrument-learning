RSpec.configure do |config|
  # travel・freeze_time で時間を進める
  config.include ActiveSupport::Testing::TimeHelpers

  # ログインの回数制限がテストの間で引き継がれないようにする
  config.before { Rails.cache.clear }
end
