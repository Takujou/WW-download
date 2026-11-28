# WW-download

Builds WinWidget Desktop and publishes the packages to the download server. The source code
lives in a private repository; this repository holds the workflow and packaging interface, so forks contain no private source.

Run **Actions → Build and deploy → Run workflow** and pick `pro` (licensed) or `free`.

The optional **version** input sets the package version for that run, for example `1.2.0` for Pro or `1.1.1` for free. Leave it blank to use the version committed on the selected branch. Overrides update only the ephemeral runner checkout and its workspace lockfile; they are not committed back. Existing published versions cannot be overwritten.

Pro receives ongoing feature updates; free retains its existing features with plugin API compatibility updates, critical fixes, and security patches. The pipeline never merges Pro into free.

Pro accepts stable versions and historical `-pre` versions, always with licensing enabled. The paid update directory and channel retain the legacy `pre` identifier for existing clients and leases. `scripts/Build-Desktop.ps1` calls the source repository's release scripts and includes installer and portable checksums in `latest.json`.

| Kind | Name | Purpose |
| --- | --- | --- |
| secret | `WW_PRE_TOKEN` | Fine-grained token, Contents: read on the source repo |
| secret | `WINWIDGET_LICENSE_PUBLIC_KEY` | Base64 Ed25519 public key embedded in Pro builds |
| secret | `DEPLOY_SSH_KEY` / `DEPLOY_KNOWN_HOSTS` | Upload key for the deploy user, server host key |
| secret (optional) | `SIGN_PFX_BASE64` / `SIGN_PFX_PASSWORD` | Code-signing certificate; unsigned without it |
| variable | `SOURCE_REPO` | `Takujou/WinWidget-Desktop` |
| variable | `DEPLOY_HOST` / `DEPLOY_PORT` / `DEPLOY_USER` / `DEPLOY_PATH` | Upload target |

Packages land in `DEPLOY_PATH/<channel>/<version>/`, with `DEPLOY_PATH/<channel>/latest.json`
describing the newest build.
