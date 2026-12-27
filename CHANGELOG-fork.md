# Changelog of the fork

Releases of [czerep1991/openvpn-ui](https://github.com/czerep1991/openvpn-ui), a fork of
[OZON08/openvpn-ui](https://github.com/OZON08/openvpn-ui). This file covers only what the fork
changes and which upstream state a release is based on. Upstream changes are in
[CHANGELOG.md](CHANGELOG.md), every fork patch with its reason in [docs/patches.md](docs/patches.md).

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/). Fork releases
use their own [Semantic Versioning](https://semver.org/spec/v2.0.0.html) numbers, independent of
the four-part upstream versions. A tag `vX.Y.Z` publishes the image
`ghcr.io/czerep1991/openvpn-ui` as `X.Y.Z`, `X.Y`, `X` and `stable`. The image of the newest
release is rebuilt every week with current Alpine packages, so the tags move to new digests
while the code stays the same. The digest of the first build is in the release notes.

## [Unreleased]

### Fixed

- The UI shows the version of the fork, for example `1.0.3` in the menu, on the login page and in
  the footer, instead of `1.0.0.0-dev` of upstream. Images of later `main` commits show the last
  release with the commit, for example `1.0.3-2-gabc1234`.

## [1.0.2] - 2026-12-20

Security release, based on upstream `main` at
[`43543c7`](https://github.com/OZON08/openvpn-ui/commit/43543c7) like 1.0.1. Update from 1.0.x
without changes to the deployment. Certificates whose names start with `.` or `-` can no longer
be managed in the UI.

### Added

- `SECURITY.md`: supported versions and private vulnerability reporting through GitHub.

### Security

- Renew, revoke and remove check every value the request carries before the scripts get it: the
  local IP (an address or `dynamic.pool`), the serial (hex) and the 2FA name. A user may renew
  their own certificate, and a local IP with a tab wrote a broken line into `pki/index.txt`.
  After that `easyrsa gen-crl` failed, so no certificate could be revoked any more.
- Certificate names may no longer start with `.` or `-`.
- A new user no longer gets the id of a deleted user. Before, the new user took over the deleted
  user's certificates, and a session of the deleted user that was still open logged in as the new
  user, also as an administrator. Deleting a user removes its certificate assignments, and the
  start removes the assignments left by earlier versions.
- The 2FA QR code of a certificate, which holds the TOTP secret, is shown only to its owner and to
  administrators. Before, every logged-in user could load the QR code of any certificate.
- The login gives the session a new id and a new CSRF token, so a session id planted before the
  login is worthless.
- The 2FA QR code is saved with mode `600`, and `genclient.sh` no longer prints the secret.
- Removing the last certificate of a name deletes only its own 2FA secret. The name was used as a
  regex, so `none` of a certificate without 2FA, or a name with `.`, deleted the secrets of other
  users too.

### Fixed

- Certificate actions run one at a time. Two at once failed silently, because EasyRSA locks the
  PKI: of four certificates created at the same time, three were missing.
- A failed revoke, renew or remove shows its error instead of a plain reload. A failed revoke
  restores `pki/index.txt`, so the record keeps its name, local IP and 2FA name.
- Removing the last certificate of a name removes its static IP file. A new certificate of the
  same name got the old address.
- Deleting a user and its certificate assignments happens in one transaction. Creating a user with
  a name that is taken shows a warning instead of doing nothing.

## [1.0.1] - 2026-12-20

Same code as 1.0.0, based on upstream `main` at
[`43543c7`](https://github.com/OZON08/openvpn-ui/commit/43543c7).

### Fixed

- **`latest` follows `main` again** - the build of a release tag also published `latest`, and the
  weekly rebuild of the release would have moved it back to the release every Monday.

### Changed

- **Fork documentation in English** - `docs/patches.md` and `docs/upstream-sync.md`.

## [1.0.0] - 2026-12-20

First release of the fork. Based on upstream `main` at
[`43543c7`](https://github.com/OZON08/openvpn-ui/commit/43543c7) (upstream version
`1.0.0.0-dev`, unreleased), with all its security fixes, the German translation and the
monitoring with optional InfluxDB export.

### Added

- **Image on GHCR** - `ghcr.io/czerep1991/openvpn-ui`, built for `linux/amd64`. Every build runs
  `go vet`, the tests and `govulncheck`, starts the image in a test (login with CSRF token,
  dashboard, PKI access) and is published only when Trivy finds no critical vulnerability with a
  fix. `main` is published as `latest` and rebuilt every week.
- **Release tags** - `vX.Y.Z` publishes `X.Y.Z`, `X.Y`, `X` and `stable` and creates the GitHub
  release from this file. The newest release is rebuilt every week as well.
- **Demo environment for the screenshots** - `docs/screenshots/demo-env.sh` starts an OpenVPN
  server, the UI and two test clients with made-up certificates, and `capture.mjs` writes the
  screenshots in the README.

### Fixed

- **Read-only `server.conf`** - with `server.conf` mounted read-only, `start.sh` no longer stops
  granting the web user access to the PKI, so certificates can be created again. Busybox `find`
  skipped `chmod` after a failed `chgrp`.
- **Login form with autofill** - autofilled login and password stay readable in the dark theme.
- **Dark theme** - no grey band above the footer, dark scrollbars, a visible logo, no horizontal
  scrollbar under the menu, a readable API page, and the certificate table scrolls on narrow
  screens instead of hiding Renew, Revoke and Delete.

### Security

- **Go 1.27.5** and current Go modules, `govulncheck` reports no vulnerabilities in called code.
- **Pinned base images** - `golang:1.27.5-alpine` and `alpine:3.25.1` are pinned by digest and
  updated through Dependabot. `apk upgrade` in the final stage still pulls package fixes into
  every rebuild.

[Unreleased]: https://github.com/czerep1991/openvpn-ui/compare/v1.0.2...HEAD
[1.0.2]: https://github.com/czerep1991/openvpn-ui/compare/v1.0.1...v1.0.2
[1.0.1]: https://github.com/czerep1991/openvpn-ui/compare/v1.0.0...v1.0.1
[1.0.0]: https://github.com/czerep1991/openvpn-ui/releases/tag/v1.0.0
