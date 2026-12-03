namespace :instruments do
  desc "db/seeds の departments.csv・instruments.csv から診療科と器具を取り込む"
  task import: :environment do
    puts InstrumentImporter.new.call
  rescue InstrumentImporter::Error => e
    abort "取り込みを中止しました：#{e.message}"
  end
end
