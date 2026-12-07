# 開発・デモ用のデータを入れる（bin/rails db:seed）。何度実行してもよい。
# 器具・診療科の取り込み（instruments:import と同じ）と、サンプルユーザーの作成を行う。

# テスト用の DB には入れない。テストは「自分で作ったデータだけがある」前提で数えるため。
# （bin/rails db:prepare は、DB を新しく作ったときに自動でこのファイルを実行する）
return if Rails.env.test?

# サンプルユーザーの習得状況は器具を使うので、先に器具・診療科を取り込む（何度実行しても同じ結果になる）。
# bin/rails db:prepare は DB を新しく作ったときにこのファイルを実行するので、ここで取り込んでおけば順番が崩れない
puts InstrumentImporter.new.call

missing = SampleUsersSeeder.new.call
puts "サンプルユーザー：#{User.kind_sample.count}人"
puts "見つからなかった器具（取り込みを先に実行してください）：#{missing.join('、')}" if missing.any?
