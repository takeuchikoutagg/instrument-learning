# 開発・デモ用のデータを入れる（bin/rails db:seed）。何度実行してもよい。
# 先に bin/rails instruments:import で器具を取り込んでおくこと。

# テスト用の DB には入れない。テストは「自分で作ったデータだけがある」前提で数えるため。
# （bin/rails db:prepare は、DB を新しく作ったときに自動でこのファイルを実行する）
return if Rails.env.test?

missing = SampleUsersSeeder.new.call
puts "サンプルユーザー：#{User.kind_sample.count}人"
puts "見つからなかった器具（取り込みを先に実行してください）：#{missing.join('、')}" if missing.any?
