# Łatki forka

Własne zmiany względem [OZON08/openvpn-ui](https://github.com/OZON08/openvpn-ui) (`upstream/main`), bez zwykłych podbić zależności. Przy każdym merge'u upstreamu sprawdź, czy łatka jest nadal potrzebna. Jeśli upstream ją przyjął, usuń wpis.

| # | Pliki | Co zmienia | Dlaczego | Upstream |
|---|---|---|---|---|
| 1 | `.github/workflows/docker-build.yml`, `docker-build-dev.yml`, `dockerhub-description.yml` | Joby dostają `if: github.repository == 'OZON08/openvpn-ui'` | Wymagają sekretów Docker Hub OZON08, w forku zawsze by padały. Warunek zamiast usunięcia plików zapobiega konfliktom przy merge'u | do zgłoszenia (przyda się każdemu forkowi) |
| 2 | `.github/workflows/build.yml`, `.github/scripts/smoke-test.sh` | Własny pipeline: Go checks, build amd64 bez cache, test uruchomienia, bramka Trivy (krytyczne z poprawką), push do `ghcr.io/czerep1991/openvpn-ui` | Cotygodniowa przebudowa i publikacja tylko obrazu bez krytycznych podatności | nie (specyficzne dla forka); sam `smoke-test.sh` można zaproponować |
| 3 | `Dockerfile.ci` | `alpine` przypięty po wersji i digeście (zamiast `latest`), `golang` po digeście, `apk upgrade --no-cache` w etapie końcowym | Obraz zmienia się przez PR Dependabota, a nie po cichu. `apk upgrade` sprawia, że przebudowa na przypiętym obrazie bazowym i tak dociąga poprawki pakietów | do zgłoszenia (`apk upgrade`, przypięcie) |
| 4 | `.gitignore` | `.claude/` ignorowany oprócz `.claude/skills/`; `/CLAUDE.md` i `/docs/tasks/` ignorowane | Skille forka (np. `upstream-sync`) mają być w repo. `CLAUDE.md` i workspace zadań opisują wdrożenie, a repo jest publiczne, więc zostają tylko lokalnie. Jeśli upstream doda własny `CLAUDE.md`, trzeba to rozwiązać przy merge'u | nie |
| 5 | `docs/patches.md`, `docs/upstream-sync.md`, `.claude/skills/` | Dokumentacja forka | Własne utrzymanie | nie |

## Podbicia zależności (poza tabelą, dla kontekstu)

- 2026-12-18 (OVU-1): Go 1.26.10 → 1.26.12 (`go.mod`, `Dockerfile.ci`), `golang.org/x/net` v0.62.0 → v0.64.0, `go.opentelemetry.io/otel*` v1.45.0 → v1.47.0, oraz zależne `golang.org/x/*`. Usuwa 7 podatności osiągalnych według `govulncheck`. Upstream prawdopodobnie zrobi to sam przez Dependabota, więc przy merge'u bierz wyższą wersję.
