class ApiDocsController < ActionController::API
  def index
    send_file Rails.root.join('docs/api.html'), type: 'text/html', disposition: 'inline'
  end

  def schema
    send_file Rails.root.join('docs/openapi.yaml'), type: 'application/yaml', disposition: 'inline'
  end
end
