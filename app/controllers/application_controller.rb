class ApplicationController < ActionController::API
  before_action :authenticate_user_with_token

  rescue_from ActionController::ParameterMissing do |error|
    render json: { message: "Missing required parameter: #{error.param}" }, status: :bad_request
  end

  respond_to :json

  protected

  def authenticate_user_with_token
    # Accept a single RFC 6750 bearer credential, never URL/body parameters.
    authorization = request.authorization
    token = authorization[/\ABearer +([A-Za-z0-9\-._~+\/]+=*)\z/i, 1] if authorization.is_a?(String)
    @current_user = User.where(token: token).first if token.present?
    return if @current_user

    response.set_header('WWW-Authenticate', 'Bearer realm="Labadee API"')
    render json: { message: 'Invalid token' }, status: :unauthorized
  end

  def document_id?(value)
    value.is_a?(String) && BSON::ObjectId.legal?(value)
  end
end
