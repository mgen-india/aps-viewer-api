Rails.application.routes.draw do
  # ── Health check ───────────────────────────────────────────────────────────
  get "/health", to: proc { [ 200, {}, [ "ok" ] ] }
  get "/api/health", to: proc { [ 200, {}, [ "ok" ] ] } # reachable through the web proxy

  # ── API ────────────────────────────────────────────────────────────────────
  namespace :api do
    namespace :v1 do
      # Auth
      get  "auth/login",        to: "auth#login"
      get  "auth/callback",     to: "auth#callback"
      get  "auth/status",       to: "auth#status"
      post "auth/logout",       to: "auth#logout"
      get  "auth/viewer-token", to: "auth#viewer_token"

      # Hubs + Projects
      get "hubs",                  to: "hubs#index"
      get "hubs/:hub_id/projects", to: "hubs#projects"

      # Folders + Items
      get "hubs/:hub_id/projects/:project_id/folders",        to: "projects#top_folders"
      get "projects/:project_id/folders/:folder_id/contents", to: "folders#contents"
      get "projects/:project_id/items/:item_id/versions",     to: "items#versions"

      # Model Derivative
      get "translate/:urn/status", to: "translations#status"

      # Public share links and forced re-translation are off for this release:
      # share links expose an app-wide token to anonymous visitors.

      # Viewer
      get "viewer/auth/:urn", to: "viewer_auth#show"
    end
  end
end
