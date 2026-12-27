# APS Viewer API

Rails API for APS Viewer. It handles Autodesk (APS) sign-in and reads ACC hubs, projects, folders and files for the signed-in user. Intended for internal use.

Frontend: [aps-viewer-web](https://github.com/mgen-india/aps-viewer-web)

**Stack:** Ruby 4.0.10, Rails 8.1, PostgreSQL 16, Puma, [aps_client](https://github.com/mgen-india/aps_client) (private gem).

## Environment variables

Start from `.env.sample`. Never commit `.env`.

| Variable | Needed in | Purpose |
|---|---|---|
| `APS_CLIENT_ID` | all | APS app client ID |
| `APS_CLIENT_SECRET` | all | APS app client secret |
| `APS_SCOPE` | all | `data:read viewables:read user-profile:read account:read`. Keep it read-only: the token reaches the browser |
| `APS_BASE_URL` | optional | Default `https://developer.api.autodesk.com` |
| `APS_CALLBACK_URL` | all | `<web URL>/api/v1/auth/callback`, registered on the APS app |
| `FRONTEND_URL` | all | Web URL, used for CORS |
| `FRONTEND_ADMIN_URL` | all | Where to land after sign-in: `<web URL>/admin` |
| `SECRET_KEY_BASE` | production | `openssl rand -hex 64`, different per environment |
| `DATABASE_URL` | production | `postgresql://user:password@host:5432/dbname` |
| `RAILS_LOG_LEVEL` | optional | Default `info` |

## Local development without Docker

Needs Ruby 4.0.10, PostgreSQL and a GitHub token with read access to `aps_client`.

```bash
export BUNDLE_GITHUB__COM="x-access-token:<token>"
bundle install
cp .env.sample .env
bin/rails db:prepare
bin/rails server
```

The API runs on `http://localhost:3000`. When the web app runs with `ng serve`, set these in `.env`:

```bash
APS_CALLBACK_URL="http://localhost:4200/api/v1/auth/callback"
FRONTEND_URL="http://localhost:4200"
FRONTEND_ADMIN_URL="http://localhost:4200/admin"
```

`Dockerfile.dev` builds the development image. It takes the token as the build secret `gh_token`. The Compose file that uses it is kept outside this repository.

## Production

Build the image. The token is a build secret and is not stored in the image.

```bash
GH_TOKEN=<token> docker build --platform linux/amd64 \
  --secret id=gh_token,env=GH_TOKEN -t aps-viewer-api .
```

On each release:

1. Set the variables above. `RAILS_ENV=production` is already set in the image.
2. Run `bin/rails db:prepare`. The image does not migrate on start.
3. Start the container. It listens on port 3000 over plain HTTP.

The server must provide:

- **HTTPS.** The session cookie is `Secure`, so sign-in fails over plain HTTP.
- **One hostname for web and API**, with `/api` routed to this container.
- **No direct public access** to the API container or the database.
- **Restricted access** (office or VPN IPs, or a password). The app does not check who may use it.

Health check: `GET /health` (or `GET /api/health` through the proxy) returns `ok`.

The GitHub workflow `deploy.yml` does not build or push an image. Keep it disabled until the deployment target is decided.

## Endpoints

| Method | Path | Signed in |
|---|---|---|
| GET | `/health`, `/api/health` | No |
| GET | `/api/v1/auth/login`, `/api/v1/auth/callback`, `/api/v1/auth/status` | No |
| POST | `/api/v1/auth/logout` | No |
| GET | `/api/v1/auth/viewer-token` | Yes |
| GET | `/api/v1/viewer/auth/:urn` | Yes |
| GET | `/api/v1/hubs` | Yes |
| GET | `/api/v1/hubs/:hub_id/projects` | Yes |
| GET | `/api/v1/hubs/:hub_id/projects/:project_id/folders` | Yes |
| GET | `/api/v1/projects/:project_id/folders/:folder_id/contents` | Yes |
| GET | `/api/v1/projects/:project_id/items/:item_id/versions` | Yes |
| GET | `/api/v1/translate/:urn/status` | Yes |

## ACC setup

An ACC account admin adds the APS client ID once, under **Account Admin → Custom Integrations**. Without it, users do not see their hubs.

## Checks

```bash
bin/brakeman --no-pager
bin/bundler-audit
bin/rubocop
```
