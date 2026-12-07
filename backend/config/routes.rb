Rails.application.routes.draw do
  # 動作確認用（起動していれば 200）
  get "up" => "rails/health#show", as: :rails_health_check

  namespace :api, defaults: { format: :json } do
    resource :registration, only: :create
    resource :session, only: %i[create destroy]
    resource :demo_session, only: :create
    resource :me, only: %i[show update], controller: "mes"
    resource :progress, only: :show
    resources :departments, only: :index
    resource :learnings, only: :update, controller: "bulk_learnings"
    # 他のユーザーは見るだけ（変える API は作らない）
    resources :users, only: :show do
      get :learned_instruments, on: :member
    end
    resources :instruments, only: %i[index show] do
      resource :learning, only: %i[update destroy]
    end

    # 上のどれにも当てはまらない /api の URL は、JSON の 404
    match "*path", to: "not_found#show", via: :all
  end

  # 画面（React）の URL（/、/instruments/3 など）は、画面の index.html を返す（本番用）。
  # /rails（画像など）と、ファイル名の付いた URL（/assets/x.js など）は対象にしない
  root "frontend#index"
  get "*path", to: "frontend#index", format: false,
               constraints: ->(request) { !request.path.start_with?("/rails/") && !request.path.match?(/\.[a-z0-9]+\z/i) }
end
