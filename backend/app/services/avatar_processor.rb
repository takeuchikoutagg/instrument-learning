# プロフィール画像を確かめて、作り直す（要件3-3、設計8-2・10章）。
# - 形式はファイル名ではなく中身で判定する（JPEG／PNG／WebP）。5MB まで
# - 中央を正方形に切り抜いて 256×256 に縮小し、WebP で保存する
# - 作り直した画像だけを保存し、元のファイルはそのまま配信しない（撮影場所などの付加情報も消える）
class AvatarProcessor
  MAX_BYTES = 5.megabytes
  ALLOWED_TYPES = %w[image/jpeg image/png image/webp].freeze
  SIZE = 256

  class Invalid < StandardError; end

  Result = Data.define(:io, :filename, :content_type)

  def initialize(upload)
    @upload = upload
  end

  def call
    raise Invalid, "は5MB以下の画像を選んでください" if @upload.size > MAX_BYTES

    type = Marcel::MimeType.for(@upload.tempfile)
    raise Invalid, "は JPEG／PNG／WebP の画像を選んでください" unless ALLOWED_TYPES.include?(type)

    processed = ImageProcessing::Vips
      .source(@upload.tempfile.path)
      .resize_to_fill(SIZE, SIZE, crop: :centre)
      .convert("webp")
      .saver(strip: true, quality: 85)
      .call

    Result.new(io: processed, filename: "avatar.webp", content_type: "image/webp")
  rescue Vips::Error
    raise Invalid, "は画像として読み込めませんでした"
  end
end
