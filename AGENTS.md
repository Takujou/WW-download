# Download pipeline

- This public repository builds private `Takujou/WinWidget-Desktop` sources. Never commit source snapshots, compiler logs, credentials, or signing material.
- Keep manual dispatch and the existing secret/variable names. `scripts/Build-Desktop.ps1` is the packaging interface; private source stays under `src/` on the ephemeral runner.
- `Pre` is paid early access and must build a `-pre` version with licensing enabled. `free` builds only explicitly released stable versions. Do not promote a version or merge source branches as part of pipeline maintenance.
- Preserve `latest.json` fields and `DEPLOY_PATH/<channel>/<version>` paths. Publish only installers, portable archives, hashes, public certificates, and signing reports.
- Published versions are immutable. Set `updater: 1` only for sources with the maintained automatic updater and installer restart contract. Pre packages must be served through the authenticated cloud API; `deploy/nginx-downloads.conf` blocks the old static Pre routes.
- Do not echo compiler source excerpts or upload full build logs as public artifacts.
- Keep scripts and diagnostics in English, reuse shared helpers, and validate PowerShell/YAML locally. Do not add unnecessary tests or documentation.
- Ask before pushing, dispatching builds, deploying, or changing secrets unless the user has already authorized that action. Use the user's configured Git identity. Do not use worktrees or subagents.
- Use Conventional Commits, such as `ci: validate source release channels`, `fix(packaging): include installer checksums`, or `docs: clarify build configuration`. Split unrelated changes into separate commits.
