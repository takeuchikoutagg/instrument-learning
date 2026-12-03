require "csv"

# 開発者が書いた CSV から、診療科と器具を取り込む（設計9章）。
# - 診療科は name、器具は code が同じなら更新し、なければ追加する
# - 器具と診療科の紐づけは CSV の内容に合わせて作り直す
# - 習得状況には触れない。CSV から消した器具も削除しない
# - 全体を1つのトランザクションで行い、途中で失敗したら何も変えない
class InstrumentImporter
  class Error < StandardError; end

  Result = Data.define(:departments_created, :departments_updated, :instruments_created, :instruments_updated) do
    def to_s
      "診療科：追加#{departments_created}件・更新#{departments_updated}件、" \
        "器具：追加#{instruments_created}件・更新#{instruments_updated}件"
    end
  end

  DEFAULT_DIR = Rails.root.join("db/seeds")

  def initialize(dir: DEFAULT_DIR)
    @dir = Pathname(dir)
  end

  def call
    counts = Hash.new(0)

    ActiveRecord::Base.transaction do
      departments = import_departments(counts)
      import_instruments(departments, counts)
    end

    Result.new(
      departments_created: counts[:departments_created],
      departments_updated: counts[:departments_updated],
      instruments_created: counts[:instruments_created],
      instruments_updated: counts[:instruments_updated]
    )
  end

  private

  def import_departments(counts)
    each_row("departments.csv") do |row, line|
      name = row["name"].to_s.strip
      raise Error, "departments.csv #{line}行目：name が空です" if name.empty?

      department = Department.find_or_initialize_by(name: name)
      department.position = Integer(row["position"].to_s.strip, exception: false) ||
        raise(Error, "departments.csv #{line}行目：position は整数で書いてください")
      count_save(department, :departments, counts)
    end

    Department.all.index_by(&:name)
  end

  def import_instruments(departments, counts)
    each_row("instruments.csv") do |row, line|
      code = row["code"].to_s.strip
      name = row["name"].to_s.strip
      raise Error, "instruments.csv #{line}行目：code が空です" if code.empty?
      raise Error, "instruments.csv #{line}行目：name が空です" if name.empty?

      department_names = row["departments"].to_s.split(";").map(&:strip).reject(&:empty?).uniq
      raise Error, "instruments.csv #{line}行目：departments が空です" if department_names.empty?

      unknown = department_names - departments.keys
      if unknown.any?
        raise Error, "instruments.csv #{line}行目：departments.csv にない診療科です（#{unknown.join('、')}）"
      end

      instrument = Instrument.find_or_initialize_by(code: code)
      instrument.assign_attributes(
        name: name,
        image_author: presence(row["image_author"]),
        image_license: presence(row["image_license"]),
        image_source_url: presence(row["image_source_url"])
      )
      changed = instrument.new_record? || instrument.changed?
      instrument.save!

      new_ids = departments.values_at(*department_names).map(&:id).sort
      if instrument.department_ids.sort != new_ids
        instrument.department_ids = new_ids
        changed = true
      end

      changed = true if attach_image(instrument, presence(row["image"]), line)

      counts[instrument.previously_new_record? ? :instruments_created : :instruments_updated] += 1 if changed
    end
  end

  # 写真を添付する。同じファイルが付いていれば付け直さない。添付したら true
  def attach_image(instrument, filename, line)
    return false if filename.nil?

    path = @dir.join("images", filename)
    raise Error, "instruments.csv #{line}行目：画像 #{filename} が db/seeds/images にありません" unless path.file?

    checksum = OpenSSL::Digest::MD5.base64digest(path.binread)
    return false if instrument.image.attached? && instrument.image.blob.checksum == checksum

    instrument.image.attach(io: path.open("rb"), filename: filename)
    true
  end

  def count_save(record, kind, counts)
    return unless record.new_record? || record.changed?

    counts[record.new_record? ? :"#{kind}_created" : :"#{kind}_updated"] += 1
    record.save!
  end

  def each_row(filename)
    path = @dir.join(filename)
    raise Error, "#{path} がありません" unless path.file?

    # 1行目は見出しなので、データは2行目から
    CSV.foreach(path, headers: true, encoding: "bom|utf-8").with_index(2) { |row, line| yield row, line }
  end

  def presence(value)
    value.to_s.strip.presence
  end
end
