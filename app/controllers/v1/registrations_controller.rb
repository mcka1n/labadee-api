module V1
  class RegistrationsController < BaseController
    skip_before_action :authenticate_user_with_token, :only => [:create]
    before_action :prevent_token_caching, only: :create
    respond_to :json

    def create
      user = User.new(user_params)
      if user.save
        render :json => {:auth_token=>user.token, :email=>user.email}, :status => 201
        return
      else
        warden.custom_failure!
        render :json => user.errors, :status => 422
      end
    end

    private

    def user_params
      #Todo: add username
      params.require(:user).permit(:email, :password)
    end

    def prevent_token_caching
      response.set_header('Cache-Control', 'no-store')
    end
  end
end
