class Api::V1::AuthController < ApplicationController
  include Authenticatable

  before_action :validate_token, only: [ :status ]
  before_action :require_3_legged_token, only: [ :viewer_token ]
  # Initiates the three-legged OAuth flow by redirecting the user to the authorization URL
  def login
    session[:oauth_state] = SecureRandom.hex(24)
    url = Auth::AuthService.auth_url(callback_url)
    redirect_to "#{url}&#{{ state: session[:oauth_state] }.to_query}", allow_other_host: true
  end

  # Handles the callback from the authorization server, exchanges the authorization code for an access token, and stores it in the session
  def callback
    expected_state = session.delete(:oauth_state)
    unless expected_state && ActiveSupport::SecurityUtils.secure_compare(expected_state, params[:state].to_s)
      render json: { error: "Invalid OAuth state. Start the sign-in again." }, status: :forbidden
      return
    end

    code = params[:code]
    if code.nil?
      render json: { error: "Authorization code not provided" }, status: :bad_request
      return
    end
    token_response = Auth::AuthService.exchange_code_for_token(code, callback_url)
    reset_session
    session[:aps_access_token]  = token_response["access_token"]
    session[:aps_refresh_token] = token_response["refresh_token"]
    session[:aps_expires_at]    = Time.current.to_i + token_response["expires_in"].to_i

    redirect_to ENV.fetch("FRONTEND_ADMIN_URL", "http://localhost/admin"),
                allow_other_host: true
  end

  # Endpoint to check if the user is authenticated and return user information
  def status
    if session[:aps_access_token].present? && Time.current.to_i < session[:aps_expires_at].to_i
      user_info = Auth::AuthService.fetch_user_info(session[:aps_access_token])
      render json: {
        # TODO: Replace with actual user info retrieval logic
        authenticated: true,
        user: {
          name: user_info["name"],
          email: user_info["email"],
          job_title: user_info["job_title"]
        }
      }
    else
      render json: { authenticated: false }
    end
  end

  def logout
    token = session[:aps_access_token]
    Auth::AuthService.revoke_token(token) if token.present?
    revoke_refresh_token(session[:aps_refresh_token])
    reset_session
    render json: { message: "Logged out successfully" }
  end


  # Returns the current 3-legged token for use in the viewer.
  # ACC models require a 3-legged token — 2-legged doesn't have
  # access to models uploaded through ACC.
  def viewer_token
    token = current_access_token
    unless token
      render json: { error: "Not authenticated" }, status: :unauthorized
      return
    end
    render json: { access_token: token, expires_in: 3600 }
  end

  private

  # The gem only revokes access tokens. Without this a copied cookie stays usable.
  def revoke_refresh_token(token)
    return if token.blank?

    RestClient.post(
      "#{Auth::AuthService.base_url}/authentication/v2/revoke",
      { token: token, token_type_hint: "refresh_token" },
      Authorization: "Basic #{Base64.strict_encode64("#{ENV['APS_CLIENT_ID']}:#{ENV['APS_CLIENT_SECRET']}")}"
    )
  rescue StandardError => e
    Rails.logger.warn("Refresh token revocation failed: #{e.class}")
  end

  # Helper method to construct the callback URL based on the request environment
  def callback_url
    ENV.fetch("APS_CALLBACK_URL") do
      uri = URI.parse(request.url)
      uri.path = "/api/v1/auth/callback"
      uri.query = nil
      uri.to_s
    end
  end

  def validate_token
    Auth::AuthService.valid_access_token(session)
  end
end
