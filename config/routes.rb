Rails.application.routes.draw do
  get "up", to: "health#up"
  get "ready", to: "health#ready"
end
