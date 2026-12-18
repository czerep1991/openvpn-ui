# Dociąganie upstreamu (OZON08)

Fork: `origin` = `czerep1991/openvpn-ui`, `upstream` = `OZON08/openvpn-ui` (push do `upstream` jest wyłączony: `git remote set-url --push upstream DISABLED`). Zmiany upstreamu dociągasz **merge'em**, bez rebase'u i bez przepisywania historii. Skill: `.claude/skills/upstream-sync`.

## Kiedy

- Gdy OZON08 wypchnie coś na `main`. Sprawdzisz to przez `git fetch upstream && git log --oneline main..upstream/main`.
- Co najmniej raz w miesiącu, także dlatego, że cron w publicznym repo GitHub wyłącza się po 60 dniach bez aktywności.

## Kroki

1. Czysty stan i aktualny `main`:
   ```bash
   git status --short            # ma być pusto
   git switch main && git pull --ff-only origin main
   git fetch upstream --tags
   git log --oneline main..upstream/main
   ```
2. Gałąź i merge:
   ```bash
   git switch -c chore/upstream-sync-$(date +%Y%m%d)
   git merge --no-ff upstream/main
   ```
3. Konflikty, które trzeba przewidzieć (lista łatek w `docs/patches.md`):
   - `.github/workflows/docker-build*.yml`, `dockerhub-description.yml`: zachowaj linię `if: github.repository == 'OZON08/openvpn-ui'`, resztę weź z upstreamu;
   - `Dockerfile.ci`: zachowaj przypięcia `FROM …@sha256:…` i `apk upgrade`. Jeśli upstream podbił Go albo Alpine, weź wyższą wersję i nowy digest (`docker buildx imagetools inspect alpine:3.x.y`);
   - `go.mod`, `go.sum`, `vendor/`: nie poprawiaj ręcznie, rozwiąż `go.mod` na wyższe wersje, a potem przegeneruj (krok 4);
   - `.gitignore`: zachowaj wyjątek `!.claude/skills/`;
   - `CHANGELOG.md`: CI bierze wersję do tagu z pierwszego nagłówka `## [<cyfra>…]`. Nagłówek `## [Unreleased]` jest pomijany, więc tag wskazałby poprzednie wydanie. Jeśli upstream go wprowadzi, popraw krok `Version` w `build.yml`.
4. Zależności i wersja Go. **Dyrektywa `go` w `go.mod` i obraz `golang` w `Dockerfile.ci` muszą mieć tę samą wersję**, bo Dependabot podbija je osobno:
   ```bash
   timeout 900 docker run --rm --memory 4g -u $(id -u):$(id -g) -e HOME=/tmp -e GOPATH=/tmp/go -e GOCACHE=/tmp/gocache \
     -e GOTOOLCHAIN=local -e GOFLAGS=-mod=mod -v "$PWD":/app -w /app golang:<wersja>-alpine \
     sh -c 'go mod tidy && go mod vendor'
   ```
5. Kontrole lokalne (w kontenerze, w katalogu repo, z limitem czasu):
   ```bash
   timeout 900 docker run --rm --memory 4g -e GOTOOLCHAIN=local -v "$PWD":/app -w /app golang:<wersja>-alpine \
     sh -c 'apk add -q --no-cache gcc musl-dev && go vet -mod=vendor ./... && go test -mod=vendor ./... && go run golang.org/x/vuln/cmd/govulncheck@<GOVULNCHECK_VERSION z build.yml> ./...'
   timeout 900 docker build --pull --no-cache -f Dockerfile.ci -t openvpn-ui-sync:test .
   .github/scripts/smoke-test.sh openvpn-ui-sync:test
   ```
6. Przejrzyj zmiany upstreamu w plikach bezpieczeństwa: logowanie i sesje, CSRF, role, `build/assets/*.sh`, `easyrsa-tools.lib`, `start.sh`. Zgodnie z `CLAUDE.md` wymagają one przeglądu człowieka, także gdy merge przeszedł bez konfliktów. Zmiany w `start.sh` (uprawnienia w `/etc/openvpn`) i w montowaniach przekaż do repo `moje_serwery`.
7. Commit merge'a (`chore: merge upstream OZON08/main <krótki SHA>`, stopka `Refers to <ID zadania>`), push gałęzi i PR do `czerep1991/openvpn-ui:main`. Upewnij się, że PR nie idzie do OZON08 (`gh pr create --repo czerep1991/openvpn-ui --base main`). Po merge'u PR-a `build.yml` publikuje nowy obraz.

## Co blokuje publikację

`build.yml` nie publikuje obrazu, gdy padnie którakolwiek z kontroli:
- `go vet`, `go test`;
- `govulncheck`: nowa osiągalna podatność w Go albo zależnościach zatrzymuje także cotygodniową przebudowę z poprawkami Alpine, dopóki nie podbijesz Go lub modułu;
- zgodność dyrektywy `go` w `go.mod` z obrazem `golang` w `Dockerfile.ci`;
- test uruchomienia (`smoke-test.sh`);
- Trivy: krytyczna podatność z dostępną poprawką.

Nieudany cron nie daje innego sygnału niż mail z GitHub Actions. Włącz powiadomienia o nieudanych workflowach (Settings → Notifications → Actions).

## Jednorazowa konfiguracja forka

- Actions: włączyć w zakładce Actions forka. Workflowy z `schedule` w forku są domyślnie wyłączone.
- Pakiet GHCR: `openvpn-ui` dziedziczy widoczność publicznego repo, więc od pierwszej publikacji (2026-12-18) jest publiczny i serwer pobiera obraz bez logowania. Gdyby pakiet powstał od nowa jako prywatny, przełącz go w profil → Packages → openvpn-ui → Package settings → Change visibility.
- Dependabot: w forku jest domyślnie wyłączony. Alerty i security updates włączono przez API 2026-12-18 (`gh api -X PUT repos/czerep1991/openvpn-ui/vulnerability-alerts` i `…/automated-security-fixes`). Version updates (`.github/dependabot.yml`) trzeba włączyć w Settings → Code security → Dependabot version updates, bo nie ma do tego API.
- Token `gh` do pushowania zmian w `.github/workflows/` potrzebuje zakresu `workflow`: `gh auth refresh -h github.com -s workflow`.

## Obraz po merge'u

`build.yml` na `main` publikuje tagi `ghcr.io/czerep1991/openvpn-ui:<wersja z CHANGELOG>-<RRRRMMDD>`, `:latest` i `:sha-<commit>`. Digest znajdziesz w podsumowaniu uruchomienia workflowu. Na serwerze wdrażamy digest (repo `moje_serwery`).
