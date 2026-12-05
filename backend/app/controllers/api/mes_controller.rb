module Api
  class MesController < ApplicationController
    def show
      render json: MePresenter.new(Current.user).as_json
    end

    # PATCH /api/me：自分のプロフィールの変更（要件3-3、設計5-2）。
    # multipart/form-data で nickname・avatar・remove_avatar を受け付ける。どれも省略できる。
    # 変えられるのはログイン中の自分だけ（user_id は受け付けない）
    def update
      user = Current.user
      errors = {}

      user.nickname = params[:nickname] if params.key?(:nickname)
      errors.merge!(user.errors.to_hash) unless user.valid?

      avatar = nil
      if params[:avatar].present?
        begin
          avatar = AvatarProcessor.new(params[:avatar]).call
        rescue AvatarProcessor::Invalid => e
          errors[:avatar] = [ e.message ]
        end
      end

      return render_errors(errors) if errors.any?

      user.save!
      if avatar
        # 古い画像は消してから、作り直した画像だけを付ける
        user.avatar.purge if user.avatar.attached?
        user.avatar.attach(io: avatar.io, filename: avatar.filename, content_type: avatar.content_type)
      elsif params[:remove_avatar] == "true"
        user.avatar.purge if user.avatar.attached?
      end

      render json: MePresenter.new(user.reload).as_json
    end
  end
end
