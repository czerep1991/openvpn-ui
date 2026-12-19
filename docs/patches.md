# Łatki forka

Własne zmiany względem [OZON08/openvpn-ui](https://github.com/OZON08/openvpn-ui) (`upstream/main`), bez zwykłych podbić zależności. Do OZON08 niczego nie zgłaszamy. Przy każdym merge'u upstreamu sprawdź, czy łatka jest nadal potrzebna, bo upstream mógł rozwiązać to samo po swojemu. Jeśli tak, usuń wpis.

| # | Pliki | Co zmienia | Dlaczego |
|---|---|---|---|
| 1 | `.github/workflows/docker-build.yml`, `docker-build-dev.yml`, `dockerhub-description.yml` | Joby dostają `if: github.repository == 'OZON08/openvpn-ui'` | Wymagają sekretów Docker Hub OZON08, w forku zawsze by padały. Warunek zamiast usunięcia plików zapobiega konfliktom przy merge'u |
| 2 | `.github/workflows/build.yml`, `.github/scripts/smoke-test.sh` | Własny pipeline: Go checks, build amd64 bez cache, test uruchomienia, bramka Trivy (krytyczne z poprawką), push do `ghcr.io/czerep1991/openvpn-ui` | Cotygodniowa przebudowa i publikacja tylko obrazu bez krytycznych podatności |
| 3 | `Dockerfile.ci` | `alpine` przypięty po wersji i digeście (zamiast `latest`), `golang` po digeście, `apk upgrade --no-cache` w etapie końcowym | Obraz zmienia się przez PR Dependabota, a nie po cichu. `apk upgrade` sprawia, że przebudowa na przypiętym obrazie bazowym i tak dociąga poprawki pakietów |
| 4 | `.gitignore` | `.claude/` ignorowany oprócz `.claude/skills/`; `/CLAUDE.md` i `/docs/tasks/` ignorowane | Skille forka (np. `upstream-sync`) mają być w repo. `CLAUDE.md` i workspace zadań opisują wdrożenie, a repo jest publiczne, więc zostają tylko lokalnie. Jeśli upstream doda własny `CLAUDE.md`, trzeba to rozwiązać przy merge'u |
| 5 | `docs/patches.md`, `docs/upstream-sync.md`, `.claude/skills/` | Dokumentacja forka | Własne utrzymanie |
| 6 | `build/assets/start.sh`, `.github/scripts/smoke-test.sh`, `docs/docker-compose.yml` | `start.sh` pomija zarządzane ścieżki bez prawa zapisu, np. `server.conf:ro`, i wypisuje o nich `INFO`. `chgrp` i `chmod g+rwX` działają w dwóch osobnych wywołaniach `find`. Test uruchomienia ma wariant z `server.conf:ro` i sprawdza, czy `openvpn-ui` może czytać i zapisywać PKI | Busybox `find` nie uruchamia kolejnego `-exec … {} +`, gdy poprzedni się nie powiódł. Przy `server.conf:ro` nieudany `chgrp` blokował `g+rwX` na wszystkich ścieżkach, więc UI nie czytało `pki/index.txt` i nie podpisywało certyfikatów |
| 7 | `static/css/v097-custom.css` | Pola `:-webkit-autofill` dostają tło z cienia `inset` w kolorze `--v097-surface-2` i kolor tekstu `-webkit-text-fill-color: var(--v097-text)` | Przy autouzupełnianiu przeglądarka wymusza własne tło (Firefox żółte `#fffcc8`), którego `!important` autora nie nadpisze, a AdminLTE w `dark-mode` ustawia na nim biały tekst. Login i hasło były przez to nieczytelne |

## Podbicia zależności (poza tabelą, dla kontekstu)

- 2026-12-18 (OVU-1): Go 1.26.10 → 1.26.12 (`go.mod`, `Dockerfile.ci`), `golang.org/x/net` v0.62.0 → v0.64.0, `go.opentelemetry.io/otel*` v1.45.0 → v1.47.0, oraz zależne `golang.org/x/*`. Usuwa 7 podatności osiągalnych według `govulncheck`. Upstream prawdopodobnie zrobi to sam przez Dependabota, więc przy merge'u bierz wyższą wersję.
