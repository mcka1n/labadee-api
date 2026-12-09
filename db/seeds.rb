# Explicit local setup only; never run seeds automatically on server startup.
raise 'Development seeds are disabled in production' if Rails.env.production?

email = ENV.fetch('SEED_EMAIL', 'developer@example.test').strip.downcase
user = User.find_or_initialize_by(email: email)
if user.new_record?
  password = ENV['SEED_PASSWORD'].to_s
  raise 'Set SEED_PASSWORD to a password of at least 12 characters' if password.length < 12

  user.password = password
  user.save!
end

user.ensure_token!

puts "Development user #{user.email} is ready. Sign in to retrieve the API token."
