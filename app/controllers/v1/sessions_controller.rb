module V1
  class SessionsController < Devise::SessionsController
    skip_before_action :require_no_authentication, only: :create
    skip_before_action :authenticate_user_with_token, :only => [:create ]
    before_action :ensure_params_exist
    before_action :prevent_token_caching, only: :create
    respond_to :json

    def new
      super
    end

    def create
      return invalid_login_attempt unless params[:user][:email].is_a?(String) && params[:user][:password].is_a?(String)
      resource = User.find_for_database_authentication(:email=>params[:user][:email])
      return invalid_login_attempt unless resource

      if resource.valid_password?(params[:user][:password])
        resource.ensure_token!
        sign_in("user", resource, store: false)
        render :json=> {:success=>true, :auth_token=>resource.token, :email=>resource.email}
        return
      end
      invalid_login_attempt
    end

    def destroy
      sign_out(resource_name)
    end

    protected

    def prevent_token_caching
      response.set_header('Cache-Control', 'no-store')
    end
    
    def ensure_params_exist
      return if params[:user].is_a?(ActionController::Parameters) && params[:user].present?
      render :json=>{:success=>false, :message=>"missing user parameter"}, :status=>422
    end

    def invalid_login_attempt
      warden.custom_failure!
      render :json=> {:success=>false, :message=>"Error with your login or password"}, :status=>401
    end

  end
end
