Rails.application.routes.draw do
  get "up", to: "health#up"
  get "ready", to: "health#ready"
  match "api/v1(/*path)", to: "api/v1/base#not_found", via: :all
end
