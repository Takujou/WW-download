# WW-download

Builds WinWidget Desktop and publishes the packages to the download server. The source code
lives in a private repository; this repository only holds the workflow, so forks contain no
source.

Run **Actions → Build and deploy → Run workflow** and pick `Pre` (licensed) or `free`.

| Kind | Name | Purpose |
| --- | --- | --- |
| secret | `WW_PRE_TOKEN` | Fine-grained token, Contents: read on the source repo |
| secret | `WINWIDGET_LICENSE_PUBLIC_KEY` | Base64 Ed25519 public key embedded in Pre builds |
| secret | `DEPLOY_SSH_KEY` / `DEPLOY_KNOWN_HOSTS` | Upload key for the deploy user, server host key |
| secret (optional) | `SIGN_PFX_BASE64` / `SIGN_PFX_PASSWORD` | Code-signing certificate; unsigned without it |
| variable | `SOURCE_REPO` | `owner/desktop` |
| variable | `DEPLOY_HOST` / `DEPLOY_PORT` / `DEPLOY_USER` / `DEPLOY_PATH` | Upload target |

Packages land in `DEPLOY_PATH/<channel>/<version>/`, with `DEPLOY_PATH/<channel>/latest.json`
describing the newest build.
