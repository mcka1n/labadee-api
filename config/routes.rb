Rails.application.routes.draw do
  get '/docs', to: 'api_docs#index'
  get '/openapi.yaml', to: 'api_docs#schema', format: false

  scope '/v1' do
    devise_for :users, :controllers => {:registrations => "v1/registrations", :sessions => "v1/sessions"}, defaults: { format: "json" }
  end

  namespace :v1 do
    resources :events, defaults: {format: :json} do
      resources :attendees, defaults: {format: :json}
    end
  end

  root :to => redirect('/sign_in')
end
