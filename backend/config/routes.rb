Rails.application.routes.draw do
  # 動作確認用（起動していれば 200）
  get "up" => "rails/health#show", as: :rails_health_check

  namespace :api, defaults: { format: :json } do
    resource :registration, only: :create
    resource :session, only: %i[create destroy]
    resource :me, only: :show, controller: "mes"
    resource :progress, only: :show
    resources :departments, only: :index
    resources :instruments, only: :index
  end
end
