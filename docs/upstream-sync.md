# Pulling in upstream (OZON08)

Fork: `origin` = `czerep1991/openvpn-ui`, `upstream` = `OZON08/openvpn-ui` (pushing to `upstream` is disabled: `git remote set-url --push upstream DISABLED`). Upstream changes come in through a **merge**, without rebasing and without rewriting history.

## When

- When OZON08 pushes to `main`. Check with `git fetch upstream && git log --oneline main..upstream/main`.
- At least once a month, also because GitHub disables cron workflows in a public repo after 60 days without activity.

## Steps

1. Clean state and current `main`:
   ```bash
   git status --short            # must be empty
   git switch main && git pull --ff-only origin main
   git fetch upstream --tags
   git log --oneline main..upstream/main
   ```
2. Branch and merge:
   ```bash
   git switch -c chore/upstream-sync-$(date +%Y%m%d)
   git merge --no-ff upstream/main
   ```
3. Conflicts to expect (the patches are listed in `docs/patches.md`):
   - `.github/workflows/docker-build*.yml`, `dockerhub-description.yml`: keep the line `if: github.repository == 'OZON08/openvpn-ui'`, take the rest from upstream;
   - `Dockerfile.ci`: keep the `FROM …@sha256:…` pins and `apk upgrade`. If upstream bumped Go or Alpine, take the higher version and its new digest (`docker buildx imagetools inspect alpine:3.x.y`);
   - `go.mod`, `go.sum`, `vendor/`: do not fix them by hand, resolve `go.mod` to the higher versions and regenerate (step 4);
   - `.gitignore`: keep the fork's entries (`.claude/`, `/CLAUDE.md`, `/docs/tasks/`, `docs/screenshots/.demo/`);
   - `CHANGELOG.md`: CI takes the version of the `main` image tag from the first heading `## [<digit>…]`. A `## [Unreleased]` heading is skipped, so the tag would name the previous release. If upstream introduces one, fix the `Version` step in `build.yml`;
   - `README.md`: keep the fork section `About this fork` at the top, take the rest from upstream;
   - `SECURITY.md`: if upstream adds its own, keep the fork's, because it names the fork's channel and supported versions.
4. Dependencies and the Go version. **The `go` directive in `go.mod` and the `golang` image in `Dockerfile.ci` must have the same version**, because Dependabot bumps them separately:
   ```bash
   timeout 900 docker run --rm --memory 4g -u $(id -u):$(id -g) -e HOME=/tmp -e GOPATH=/tmp/go -e GOCACHE=/tmp/gocache \
     -e GOTOOLCHAIN=local -e GOFLAGS=-mod=mod -v "$PWD":/app -w /app golang:<version>-alpine \
     sh -c 'go mod tidy && go mod vendor'
   ```
5. Local checks (in a container, inside the repo, with a time limit):
   ```bash
   timeout 900 docker run --rm --memory 4g -e GOTOOLCHAIN=local -v "$PWD":/app -w /app golang:<version>-alpine \
     sh -c 'apk add -q --no-cache gcc musl-dev && go vet -mod=vendor ./... && go test -mod=vendor ./... && go run golang.org/x/vuln/cmd/govulncheck@<GOVULNCHECK_VERSION from build.yml> ./...'
   timeout 900 docker build --pull --no-cache -f Dockerfile.ci -t openvpn-ui-sync:test .
   .github/scripts/smoke-test.sh openvpn-ui-sync:test
   ```
6. Review the upstream changes in security-relevant files: login and sessions, CSRF, roles, `build/assets/*.sh`, `easyrsa-tools.lib`, `start.sh`. They need a human review, even when the merge had no conflicts. Pass changes of `start.sh` (permissions in `/etc/openvpn`) and of the mounts on to the deployment repository.
7. Merge commit (`chore: merge upstream OZON08/main <short SHA>`, footer `Refers to <task ID>`), push the branch and open a PR to `czerep1991/openvpn-ui:main`. Make sure the PR does not go to OZON08 (`gh pr create --repo czerep1991/openvpn-ui --base main`). After the PR is merged, `build.yml` publishes a new `latest` image. Add the merge to `[Unreleased]` in `CHANGELOG-fork.md` and release it as a new tag `vX.Y.Z` with its own section in `CHANGELOG-fork.md`.

## What blocks publishing

`build.yml` publishes no image when any of these checks fails:
- `go vet`, `go test`;
- `govulncheck`: a new reachable vulnerability in Go or a dependency also stops the weekly rebuild with Alpine fixes, until Go or the module is bumped;
- the `go` directive in `go.mod` matches the `golang` image in `Dockerfile.ci`;
- the start test (`smoke-test.sh`);
- Trivy: a critical vulnerability with an available fix.

A failed cron run gives no other signal than the GitHub Actions email. Turn on notifications for failed workflows (Settings → Notifications → Actions).

## One-time setup of the fork

- Actions: enable them in the Actions tab of the fork. Workflows with `schedule` are disabled in forks by default.
- GHCR package: `openvpn-ui` inherits the visibility of the public repo, so it has been public since its first publication (2026-12-18) and can be pulled without logging in. If the package is ever created again as private, switch it in profile → Packages → openvpn-ui → Package settings → Change visibility.
- Dependabot: disabled in forks by default. Alerts and security updates were enabled through the API on 2026-12-18 (`gh api -X PUT repos/czerep1991/openvpn-ui/vulnerability-alerts` and `…/automated-security-fixes`). Version updates (`.github/dependabot.yml`) have to be enabled in Settings → Code security → Dependabot version updates, there is no API for it.
- The `gh` token needs the `workflow` scope to push changes in `.github/workflows/`: `gh auth refresh -h github.com -s workflow`.

## Image after a merge

`build.yml` on `main` publishes `ghcr.io/czerep1991/openvpn-ui:<version from CHANGELOG>-<YYYYMMDD>`, `:latest` and `:sha-<commit>`. A release tag `vX.Y.Z` publishes `:X.Y.Z`, `:X.Y`, `:X` and `:stable`. The digest is in the summary of the workflow run and in the release notes. Deployments should pin the digest.
