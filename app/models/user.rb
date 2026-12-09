require 'securerandom'

class User
  include Mongoid::Document
  # Include default devise modules. Others available are:
  # :confirmable, :lockable, :timeoutable and :omniauthable
  devise :database_authenticatable, :registerable,
         :recoverable, :rememberable, :trackable, :validatable

  ## Database authenticatable
  field :email,              type: String, default: ""
  field :encrypted_password, type: String, default: ""

  ## Recoverable
  field :reset_password_token,   type: String
  field :reset_password_sent_at, type: Time

  ## Rememberable
  field :remember_created_at, type: Time

  ## Trackable
  field :sign_in_count,      type: Integer, default: 0
  field :current_sign_in_at, type: Time
  field :last_sign_in_at,    type: Time
  field :current_sign_in_ip, type: String
  field :last_sign_in_ip,    type: String
  field :token,              type: String

  ## Confirmable
  # field :confirmation_token,   type: String
  # field :confirmed_at,         type: Time
  # field :confirmation_sent_at, type: Time
  # field :unconfirmed_email,    type: String # Only if using reconfirmable

  ## Lockable
  # field :failed_attempts, type: Integer, default: 0 # Only if lock strategy is :failed_attempts
  # field :unlock_token,    type: String # Only if unlock strategy is :email or :both
  # field :locked_at,       type: Time

  has_many :events
  has_many :attendees, :dependent => :destroy

  index({ email: 1 }, { unique: true })
  index({ token: 1 })

  before_create :generate_token

  def ensure_token!
    return token if token.present?

    # Initialize legacy users atomically, so concurrent sign-ins share one token.
    self.class.collection.find(_id: id, token: { '$in' => [nil, ''] })
      .update_one('$set' => { token: SecureRandom.hex(32) })
    reload.token
  end

  def assign_fresh_token!
    self.token = SecureRandom.hex(32)
    self.save!
  end

  private

  def generate_token
    self.token = SecureRandom.hex(32) if token.blank?
  end
end
