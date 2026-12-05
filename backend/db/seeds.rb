# 開発・デモ用のデータを入れる（bin/rails db:seed）。何度実行してもよい。
# 先に bin/rails instruments:import で器具を取り込んでおくこと。

missing = SampleUsersSeeder.new.call
puts "サンプルユーザー：#{User.kind_sample.count}人"
puts "見つからなかった器具（取り込みを先に実行してください）：#{missing.join('、')}" if missing.any?
