---
name: upstream-sync
description: Use when pulling new commits from OZON08/openvpn-ui (upstream) into this fork - merge without rebase, keep the fork patches, regenerate vendor/, run the checks and open a PR to the fork's own main.
---

# Upstream sync

Procedure: `docs/upstream-sync.md`. Patches to keep: `docs/patches.md`.

1. Start or resume a task through `development-workflows:task` (prefix `OVU-`), branch `chore/upstream-sync-<YYYYMMDD>` from `main`. Ask before push and PR.
2. `git fetch upstream --tags`, show `git log --oneline main..upstream/main` and summarise what upstream changed, flagging security-relevant files (login and sessions, CSRF, roles, `build/assets/*.sh`, `easyrsa-tools.lib`, `start.sh`).
3. `git merge --no-ff upstream/main`. Never rebase, never force-push, never push to `upstream` (its push URL is disabled).
4. Resolve conflicts as `docs/upstream-sync.md` step 3 describes. Keep the `go` directive in `go.mod` and the `golang` image in `Dockerfile.ci` at the same version, then `go mod tidy && go mod vendor` in a container.
5. Run the checks from step 5 (vet, test, govulncheck, image build, `smoke-test.sh`), each with `timeout` and only inside the repo. Report real results.
6. Security-relevant upstream changes need a human review: list them in the PR description, and pass changes of `start.sh` or mounts on to the `moje_serwery` repo.
7. Update `docs/patches.md` when upstream took over a patch or a patch had to change.
8. PR only to `czerep1991/openvpn-ui:main` (`gh pr create --repo czerep1991/openvpn-ui --base main`), never to OZON08.
