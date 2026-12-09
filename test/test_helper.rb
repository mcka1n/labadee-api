ENV['RAILS_ENV'] ||= 'test'
require File.expand_path('../../config/environment', __FILE__)
require 'rails/test_help'
require 'geocoder/lookups/test'

Geocoder.configure(lookup: :test)

database = Mongoid.default_client.database.name
raise "Refusing to index non-test database #{database}" unless Rails.env.test? && database.end_with?('_test')
[User, Client, Event, Attendee].each(&:create_indexes)

class ActiveSupport::TestCase
  setup do
    database = Mongoid.default_client.database.name
    raise "Refusing to clean non-test database #{database}" unless Rails.env.test? && database.end_with?('_test')

    [Attendee, Event, User, Client].each(&:delete_all)
    ActionMailer::Base.deliveries.clear
    Geocoder::Lookup::Test.reset
    Geocoder::Lookup::Test.set_default_stub([{
      'coordinates' => [52.52, 13.405],
      'address' => 'Harbor Street',
      'country' => 'Germany',
      'country_code' => 'DE'
    }])
  end

  def create_user(email = 'person@example.test')
    User.create!(email: email, password: 'test-password-42')
  end

  def create_event(user, attributes = {})
    Event.create!({ name: 'Beach gathering', user_id: user.id.to_s }.merge(attributes))
  end
end

class ApiTest < ActionDispatch::IntegrationTest
  setup do
    @user = create_user
  end

  def api_headers(token = @user.token)
    headers = { 'ACCEPT' => 'application/json' }
    headers['HTTP_AUTHORIZATION'] = "Bearer #{token}" if token
    headers
  end

  def json_request(method, path, payload, credentials = {})
    public_send(method, path, params: payload.to_json,
      headers: api_headers(credentials.fetch(:token, @user.token)).merge('CONTENT_TYPE' => 'application/json'))
  end

  def json
    JSON.parse(response.body)
  end

  def assert_json_response(status)
    assert_response status
    assert_equal 'application/json', response.media_type
  end
end
