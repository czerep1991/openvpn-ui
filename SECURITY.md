# Security policy

This policy covers the fork [czerep1991/openvpn-ui](https://github.com/czerep1991/openvpn-ui)
and its image `ghcr.io/czerep1991/openvpn-ui`. The images of the upstream projects
([OZON08/openvpn-ui](https://github.com/OZON08/openvpn-ui),
[d3vilh/openvpn-ui](https://github.com/d3vilh/openvpn-ui)) on Docker Hub are not covered, and
reports sent here are not forwarded to them.

## Supported versions

| Version | Image tags | Security fixes |
|---|---|---|
| Newest [release](https://github.com/czerep1991/openvpn-ui/releases/latest) | its `X.Y.Z`, `X.Y`, `X`, `stable` | yes |
| `main` | `latest` | yes |
| Older releases | their `X.Y.Z` | no, upgrade to the newest release |

A fix is published as a new patch release. Existing tags `vX.Y.Z` are never moved. The image of
the newest release is rebuilt every week, so package fixes of the Alpine base reach it without a
new release.

## Reporting a vulnerability

Report privately through
[GitHub private vulnerability reporting](https://github.com/czerep1991/openvpn-ui/security/advisories/new)
(tab **Security**, then **Report a vulnerability**). Do not open a public pull request or
discussion about it.

Please include:

- the affected version, image tag or image digest;
- the component, for example login and sessions, CSRF, roles, certificate handling, `start.sh`;
- steps to reproduce and the impact you expect.

Do not attach real private keys, certificates, `.ovpn` files, passwords or database files.
Use a test setup, for example [docs/screenshots/demo-env.sh](docs/screenshots/demo-env.sh),
which builds a throwaway PKI.

## What to expect

The fork is maintained in spare time, so there are no guaranteed response times. The report is
answered in its advisory. A confirmed vulnerability is fixed in a new patch release, and the
advisory is published together with that release. Tell us in the report whether and how you want
to be credited.

## Scope

In scope is everything this repository builds: the Go application, the templates and static
files, the scripts in `build/assets/` and the image. This includes upstream code that the image
ships.

Out of scope:

- OpenVPN itself and the server image `ozon08/openvpn-server`;
- the configuration of a deployment, for example the UI reachable from the internet without TLS
  or default passwords left unchanged;
- vulnerabilities in base image packages that have no fix yet. Every build fails on a critical
  vulnerability with a fix (Trivy), and the weekly rebuild picks up new fixes.
