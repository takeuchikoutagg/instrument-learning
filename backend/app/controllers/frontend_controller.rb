# 画面（React）の URL を開いたときに、画面のファイル（index.html）を返す（本番用）。
# 開発中は Vite がこの役をするが、本番では Rails が画面と API の両方を配信する（要件9章）。
# 画面を表示するだけなので、ログインの確認や CSRF の確認はしない（ApplicationController を継がない）
class FrontendController < ActionController::API
  # 本番用の箱（Dockerfile）で、ビルドした画面の index.html をここに置く。
  # public/ に置くと1年間キャッシュされてしまうため、別の場所にしている
  INDEX_PATH = Rails.root.join("spa", "index.html")

  def index
    path = self.class::INDEX_PATH
    return head :not_found unless File.file?(path)

    # 新しい版を公開したら、すぐに新しい画面になるように、毎回確かめに来てもらう
    response.headers["Cache-Control"] = "no-cache"
    send_file path, type: "text/html; charset=utf-8", disposition: "inline"
  end
end
