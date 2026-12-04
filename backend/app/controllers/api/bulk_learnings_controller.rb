module Api
  # PATCH /api/learnings：習得状況のまとめて変更（編集モードの保存）。
  # 常にログイン中のユーザーの分だけを変える。リクエストの user_id は受け付けない
  class BulkLearningsController < ApplicationController
    def update
      changes = params.permit(changes: %i[instrument_id learned]).to_h.fetch("changes", nil)
      LearningBulkUpdater.new(Current.user, changes).call
      head :no_content
    rescue LearningBulkUpdater::Invalid => e
      render_errors({ changes: [ e.message ] })
    end
  end
end
