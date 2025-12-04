Rails.application.routes.draw do
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # API routes
  namespace :api do
    resources :users, only: [ :create ] do
      get :me, on: :collection
      get :financial_planners, on: :collection
    end
    resources :sessions, only: [ :create ]
    resources :time_slots, only: [ :create, :index, :destroy ]
    resources :reservations, only: [ :create, :index, :show ]

    # FPの空き枠取得エンドポイント
    get "financial_planners/:fp_id/available_slots", to: "reservations#available_slots"
  end
end
