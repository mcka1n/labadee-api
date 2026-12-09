require 'test_helper'
require 'yaml'

class ApiDocsTest < ActionDispatch::IntegrationTest
  test 'the API reference and specification are public' do
    get '/docs'
    assert_response 200
    assert_equal 'text/html', response.media_type
    assert_includes response.body, '/openapi.yaml'

    get '/openapi.yaml'
    assert_response 200
    assert_equal 'application/yaml', response.media_type
    spec = YAML.safe_load(response.body)
    assert_equal 'bearer', spec.dig('components', 'securitySchemes', 'bearerAuth', 'scheme')
    assert_equal [{ 'bearerAuth' => [] }], spec['security']
    assert_equal [], spec.dig('paths', '/v1/users', 'post', 'security')
    assert_equal [], spec.dig('paths', '/v1/users/sign_in', 'post', 'security')

    # Each documented operation must resolve to an implemented controller action.
    methods = %w[get post put patch delete]
    spec['paths'].each do |path, operations|
      operations.keys.intersection(methods).each do |method|
        url = path.gsub(/\{[^}]+\}/, BSON::ObjectId.new.to_s)
        route = Rails.application.routes.recognize_path(url, method: method)
        controller = "#{route[:controller].camelize}Controller".constantize
        assert_includes controller.action_methods, route[:action], "#{method.upcase} #{path}"
      end
    end
  end
end
