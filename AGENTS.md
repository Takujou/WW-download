# Download pipeline

- This public repository builds private `Takujou/WinWidget-Desktop` sources. Never commit source snapshots, compiler logs, credentials, or signing material.
- Keep manual dispatch and the existing secret/variable names. `scripts/Build-Desktop.ps1` is the packaging interface; private source stays under `src/` on the ephemeral runner.
- The optional version input changes only workspace package versions and their lockfile entries in the ephemeral Actions checkout. Never use it to copy Pro sources into a free build or overwrite a published version. Blank uses the selected branch's committed version.
- `pro` is the paid development branch (previously `Pre`) and always builds with licensing enabled. It accepts stable versions and historical `-pre` versions. The `pre` cloud channel and update directory remain compatibility identifiers for Pro; do not rename or expose those protected paths as part of product branding.
- `free` is a fixed-feature maintenance branch for plugin API compatibility, critical fixes, and security patches. Do not merge Pro into free or add new paid capabilities through compatibility work. Build only explicitly approved maintenance versions from that branch.
- Preserve `latest.json` fields and `DEPLOY_PATH/<channel>/<version>` paths. Publish only installers, portable archives, hashes, public certificates, and signing reports.
- Published versions are immutable. Set `updater: 1` only for sources with the maintained automatic updater and installer restart contract. Pro packages must be served through the authenticated cloud API; `deploy/nginx-downloads.conf` blocks the old static paid routes.
- A request to update or push code, or deploy the website/cloud service, does not authorize a desktop release. Without separate explicit user approval, do not bump client versions, create release tags/GitHub Releases, dispatch publication builds, or upload/replace client packages. Keep unreleased code changes under Unreleased notes.
- Do not echo compiler source excerpts or upload full build logs as public artifacts.
- Keep scripts and diagnostics in English, reuse shared helpers, and validate PowerShell/YAML locally. Do not add unnecessary tests or documentation.
- Ask before pushing, dispatching builds, deploying, or changing secrets unless the user has already authorized that action. Use the user's configured Git identity. Do not use worktrees or subagents.
- Use Conventional Commits, such as `ci: validate source release channels`, `fix(packaging): include installer checksums`, or `docs: clarify build configuration`. Split unrelated changes into separate commits.
