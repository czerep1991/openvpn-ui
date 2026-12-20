---
name: release
description: Use when publishing a stable release of this fork (tag vX.Y.Z, GHCR image X.Y.Z/X.Y/X/stable, GitHub release) - prepare CHANGELOG-fork.md in a PR, tag the merged main, watch build.yml and check the published release and image.
---

# Release of the fork

Versions: own semver of the fork (`vX.Y.Z`), independent of the four-part upstream versions.
Patch: fixes, dependency and base image bumps. Minor: upstream merge with new features. Major:
a change that needs action on deployment (mounts, socket, permissions, removed options).
Pre-release: `vX.Y.Z-rc.N`, gets only its own image tag and a GitHub pre-release.

1. Start or resume a task through `development-workflows:task` (prefix `OVU-`), branch
   `docs/release-X.Y.Z` from `main`. Ask before push, PR, tag and release.
2. Collect the changes since the last tag: `git log --oneline $(git describe --tags --abbrev=0 --match 'v[0-9]*.[0-9]*.[0-9]*')..main`.
   Never `git push --tags`: the upstream tags (`v0.9.x`) must not reach `origin`.
3. In `CHANGELOG-fork.md` move `[Unreleased]` into `## [X.Y.Z] - YYYY-MM-DD`, name the upstream
   commit the release is based on (`git merge-base main upstream/main`), update the compare links.
   User-facing wording, English, Keep a Changelog sections. Update the tag table in the README
   section `About this fork` when the major version changes.
4. When the UI changed visibly, refresh the screenshots (`docs/screenshots/README.md`, part
   "Fork"), only from `demo-env.sh`, never from a real instance.
5. PR to `czerep1991/openvpn-ui:main`, wait for green `go-checks` and `image`, the owner merges.
6. After the merge and a green build of `main`:
   `git fetch origin && git tag -a vX.Y.Z -m "vX.Y.Z" origin/main && git push origin vX.Y.Z`.
   The `Version` step fails when `CHANGELOG-fork.md` has no section for the tag.
7. Watch `build.yml` on the tag (`gh run watch`). Check `gh release view vX.Y.Z` and that
   `ghcr.io/czerep1991/openvpn-ui:X.Y.Z` and `:stable` point to the digest from the release notes
   (`docker buildx imagetools inspect`). Report real results.
8. A failed tag build publishes nothing. Fix it in a new patch version, never move or delete a
   pushed tag.
