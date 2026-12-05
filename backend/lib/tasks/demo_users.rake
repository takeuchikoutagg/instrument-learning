namespace :demo_users do
  desc "作ってから24時間を過ぎたデモ用ユーザーを削除する"
  task cleanup: :environment do
    puts "デモ用ユーザーを#{DemoUserCleaner.new.call}人削除しました"
  end
end
