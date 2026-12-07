require "active_support/core_ext/integer/time"

Rails.application.configure do
  # Settings specified here will take precedence over those in config/application.rb.

  # Code is not reloaded between requests.
  config.enable_reloading = false

  # Eager load code on boot for better performance and memory savings (ignored by Rake tasks).
  config.eager_load = true

  # Full error reports are disabled.
  config.consider_all_requests_local = false

  # Cache assets for far-future expiry since they are all digest stamped.
  config.public_file_server.headers = { "cache-control" => "public, max-age=#{1.year.to_i}" }

  # Enable serving of images, stylesheets, and JavaScripts from an asset server.
  # config.asset_host = "http://assets.example.com"

  # Store uploaded files on the local file system (see config/storage.yml for options).
  # 画像の保存先。AWS では S3（amazon）。手元で本番と同じ形を試すときだけ ACTIVE_STORAGE_SERVICE=local にする
  config.active_storage.service = ENV.fetch("ACTIVE_STORAGE_SERVICE", "amazon").to_sym

  # HTTPS だけで使う。AWS では CloudFront・ALB が HTTPS を受け持ち、Rails には転送されてくる。
  # 手元で本番用の箱を http://localhost で試すときだけ LOCAL_HTTP=1 にする（AWS では渡さない）
  local_http = ENV["LOCAL_HTTP"] == "1"

  # Assume all access to the app is happening through a SSL-terminating reverse proxy.
  config.assume_ssl = !local_http

  # Force all access to the app over SSL, use Strict-Transport-Security, and use secure cookies.
  config.force_ssl = !local_http

  # HTTPS 専用（Secure）の Cookie は、ふだんは HTTPS の通信のときしか送らない。
  # 手元の http://localhost で試すときだけ送るようにする（ブラウザは localhost を安全な場所として扱う）
  config.action_dispatch.always_write_cookie = true if local_http

  # Skip http-to-https redirect for the default health check endpoint.
  # config.ssl_options = { redirect: { exclude: ->(request) { request.path == "/up" } } }

  # Log to STDOUT with the current request id as a default log tag.
  config.log_tags = [ :request_id ]
  config.logger   = ActiveSupport::TaggedLogging.logger(STDOUT)

  # Change to "debug" to log everything (including potentially personally-identifiable information!).
  config.log_level = ENV.fetch("RAILS_LOG_LEVEL", "info")

  # Prevent health checks from clogging up the logs.
  config.silence_healthcheck_path = "/up"

  # Don't log any deprecations.
  config.active_support.report_deprecations = false

  # Replace the default in-process memory cache store with a durable alternative.
  # ログインと「デモで試す」の回数制限を数える場所。動かす箱は1つ（1プロセス）なのでメモリで足りる
  config.cache_store = :memory_store

  # Replace the default in-process and non-durable queuing backend for Active Job.
  # config.active_job.queue_adapter = :resque

  # Enable locale fallbacks for I18n (makes lookups for any locale fall back to
  # the I18n.default_locale when a translation cannot be found).
  config.i18n.fallbacks = true

  # Do not dump schema after migrations.
  config.active_record.dump_schema_after_migration = false

  # Only use :id for inspections in production.
  config.active_record.attributes_for_inspect = [ :id ]

  # Enable DNS rebinding protection and other `Host` header attacks.
  # 入ってよいホスト名（例：xxxx.cloudfront.net）。カンマ区切りで環境変数 APP_HOSTS に渡す。
  # それ以外のホスト名でのアクセスは断る
  config.hosts = ENV.fetch("APP_HOSTS", "").split(",").map(&:strip).reject(&:empty?)
  #
  # Skip DNS rebinding protection for the default health check endpoint.
  # ただし、ALB からの「動いているか」の確認（/up）は、ホスト名が IP アドレスになるので断らない
  config.host_authorization = { exclude: ->(request) { request.path == "/up" } }
end
