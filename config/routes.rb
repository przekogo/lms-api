Rails.application.routes.draw do
  get "up", to: "health#up"
  get "ready", to: "health#ready"
  namespace :api do
    namespace :v1 do
      resources :authors, only: %i[index create]
    end
  end
  match "api/v1(/*path)", to: "api/v1/base#not_found", via: :all
end
