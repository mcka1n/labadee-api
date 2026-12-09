require 'test_helper'

class AuthenticationTest < ApiTest
  test 'public registration returns a server-assigned token without a client key' do
    json_request :post, '/v1/users', { user: { email: 'new@example.test', password: 'test-password-42', token: 'chosen-token' } }, token: nil
    assert_json_response 201
    assert_equal %w[auth_token email], json.keys.sort
    assert_equal 'new@example.test', json['email']
    user = User.where(email: 'new@example.test').first
    assert_equal user.token, json['auth_token']
    refute_equal 'chosen-token', user.token
    assert_equal 'no-store', response.headers['Cache-Control']
    get '/v1/events', headers: api_headers(user.token)
    assert_json_response 200
    assert_equal 0, Client.count
  end

  test 'invalid registration returns field errors' do
    json_request :post, '/v1/users', { user: { email: 'invalid', password: 'short' } }, token: nil
    assert_json_response 422
    assert json.key?('email')
    assert json.key?('password')
  end

  test 'repeated sign-ins return the same token without establishing cookie authentication' do
    token = @user.token
    2.times do
      json_request :post, '/v1/users/sign_in', { user: { email: @user.email, password: 'test-password-42' } }, token: nil
      assert_json_response 200
      assert_equal({ 'success' => true, 'auth_token' => token, 'email' => @user.email }, json)
      assert_equal 'no-store', response.headers['Cache-Control']
      assert_equal token, @user.reload.token
    end
    get '/v1/events'
    assert_json_response 401
    get '/v1/events', headers: api_headers(token)
    assert_json_response 200
  end

  test 'sign-in initializes a missing legacy token and preserves an existing legacy token' do
    [nil, '', 'legacy-friendly_token-42'].each do |legacy_token|
      @user.set(token: legacy_token)
      json_request :post, '/v1/users/sign_in', { user: { email: @user.email, password: 'test-password-42' } }, token: nil
      assert_json_response 200
      token = json['auth_token']
      assert token.present?
      assert_equal legacy_token, token if legacy_token.present?
      get '/v1/events', headers: api_headers(token)
      assert_json_response 200
    end
  end

  test 'incorrect passwords and unknown emails share a failure response' do
    [@user.email, 'unknown@example.test'].each do |email|
      json_request :post, '/v1/users/sign_in', { user: { email: email, password: 'incorrect' } }, token: nil
      assert_json_response 401
      assert_equal({ 'success' => false, 'message' => 'Error with your login or password' }, json)
    end
  end

  test 'missing login credentials return a JSON validation response' do
    json_request :post, '/v1/users/sign_in', {}, token: nil
    assert_json_response 422
    assert_equal({ 'success' => false, 'message' => 'missing user parameter' }, json)
  end

  test 'only a single valid bearer header authenticates a resource request' do
    [nil, '', 'Bearer', 'Bearer incorrect', "Basic #{@user.token}", "Token #{@user.token}",
     "Bearer #{@user.token}, extra", "Bearer #{@user.token} extra", "Bearer >#{@user.token}"].each do |header|
      headers = { 'ACCEPT' => 'application/json' }
      headers['HTTP_AUTHORIZATION'] = header if header
      get '/v1/events', headers: headers
      assert_json_response 401
      assert_equal({ 'message' => 'Invalid token' }, json)
      assert_equal 'Bearer realm="Labadee API"', response.headers['WWW-Authenticate']
    end
    get '/v1/events', headers: { 'HTTP_AUTHORIZATION' => "bEaReR #{@user.token}" }
    assert_json_response 200
  end

  test 'legacy query credentials no longer authenticate and never override the header' do
    key = Client.create!(name: 'Legacy client').key
    get '/v1/events', params: { key: key, token: @user.token }
    assert_json_response 401
    get '/v1/events', params: { key: key, token: @user.token }, headers: api_headers('incorrect')
    assert_json_response 401
    get '/v1/events', params: { key: 'incorrect', token: { '$ne' => '' } }, headers: api_headers
    assert_json_response 200
  end

  test 'every supported resource operation requires a bearer token' do
    event = create_event(@user)
    attendee = Attendee.create!(event: event, user: @user)
    path = '/v1/events/' + event.id.to_s
    [[:get, '/v1/events'], [:post, '/v1/events'], [:get, path], [:put, path],
     [:patch, path], [:delete, path], [:get, path + '/attendees'],
     [:post, path + '/attendees'], [:get, path + '/attendees/' + attendee.id.to_s]].each do |method, url|
      public_send(method, url, headers: { 'ACCEPT' => 'application/json' })
      assert_json_response 401
    end
    assert Event.where(id: event.id).exists?
    assert Attendee.where(id: attendee.id).exists?
  end

  test 'tokens do not expire and explicit rotation invalidates the old token' do
    token = @user.token
    travel 2.years do
      get '/v1/events', headers: api_headers(token)
      assert_json_response 200
    end
    @user.assign_fresh_token!
    get '/v1/events', headers: api_headers(token)
    assert_json_response 401
    get '/v1/events', headers: api_headers
    assert_json_response 200
  end

  test 'missing and malformed registration and event envelopes return JSON errors' do
    [{}, { user: 'invalid' }, { user: [{ email: 'new@example.test' }] }].each do |payload|
      json_request :post, '/v1/users', payload, token: nil
      assert_json_response 400
      assert_equal({ 'message' => 'Missing required parameter: user' }, json)
    end
    json_request :post, '/v1/events', event: 'invalid'
    assert_json_response 400
    assert_equal({ 'message' => 'Missing required parameter: event' }, json)
  end
end
