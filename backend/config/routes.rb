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
  end
end
