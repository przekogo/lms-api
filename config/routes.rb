Rails.application.routes.draw do
  get "up", to: "health#up"
  get "ready", to: "health#ready"
  namespace :api do
    namespace :v1 do
      resources :authors, only: %i[index create]
      put "loans/:id/return", to: "returns#update", constraints: { id: /[1-9]\d*/ }
      post "books/:id/copies", to: "book_copies#create", constraints: { id: /[1-9]\d*/ }
      post "book_copies/:serial_number/loans", to: "loans#create", constraints: { serial_number: /[0-9]{6}/ }
      resources :book_copies, only: %i[index show destroy], param: :serial_number,
                              constraints: { serial_number: /[0-9]{6}/ }
      resources :books, only: %i[index create show destroy], constraints: { id: /[1-9]\d*/ }
    end
  end
  match "api/v1(/*path)", to: "api/v1/base#not_found", via: :all
end
