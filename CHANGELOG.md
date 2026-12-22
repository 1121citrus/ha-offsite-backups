# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [1.1.14] - 2026-12-21

### Security

- Raised the `urllib3` floor in `requirements.txt` to 2.8.1
  (Dependabot #21). This applies to the Python 3.12 environment;
  awscli-2's Python 3.9 keeps urllib3 2.6.3.
- Added `CVE-2026-144963` (`docutils` 0.16, TeX injection in the LaTeX
  writer) to `.scoutignore`. The fix needs docutils 0.23.1, awscli-2
  requires `docutils < 0.20`, and the CLI never uses the LaTeX writer.
  Recorded in `SECURITY.md`.

## [1.1.13] - 2026-12-18

### Security

- Refresh the AL2023 package layer with a new `DNF_UPGRADE_DATE` build
  argument that keys the `dnf upgrade` layer. 1.1.12 shipped
  `python3-docutils` 0.16-4.amzn2023.0.2, which carries CVE-2026-144965
  (HIGH, fixed in 0.16-4.amzn2023.0.3).

## [1.1.12] - 2026-12-16

### Security

- Build supercronic with `golang:1.27.5-alpine` (was 1.27.4). The Go
  standard library in 1.27.4 carries CVE-2026-97044, CVE-2026-97047,
  CVE-2026-97048, CVE-2026-97049 and CVE-2026-97053 (HIGH), all fixed in
  1.27.5. Trivy reported them against `usr/local/bin/supercronic` in
  1.1.11.
- Rebase on aws-backup-base 1.2.5 (supercronic built with Go 1.27.5). Docker
  Scout reads the base layer's copy of supercronic even when this image
  replaces it, so 1.2.4 still failed the Scout gate with the Go 1.27.4
  stdlib findings.

## [1.1.11] - 2026-12-10

### Security

- Raised `requirements.txt` floors to `cryptography` 51.0.1, `urllib3`
  2.8.0, and `zipp` 4.1.2 (Dependabot #18, #19, #20). These apply to
  the Python 3.12 environment; awscli-2's Python 3.9 keeps urllib3 2.6.3.
- Added a reviewed `.grype.yaml` entry for urllib3 GHSA-gh4c-6fx4-qh6g
  (MEDIUM, fixed only in 2.8.0, which requires Python 3.10+). The four
  HIGH Scout findings (CVE-2026-44431, -44432, -97687, -97689) were
  already reviewed entries in `.scoutignore` and `.trivyignore`.

## [1.1.10] - 2026-12-06

### Security

- Rebuilt on current AL2023 packages (`dnf upgrade --releasever=latest`),
  fixing ten HIGH Trivy findings in 1.1.9: `glibc` (CVE-2026-84243),
  `gpgme`/`python3-gpg` (CVE-2026-129975), `python3`/`python3-libs`
  (CVE-2026-115791, CVE-2026-15310), and `sqlite-libs`
  (CVE-2026-119586).
- Replaced awscli-2's `python3-urllib3` 1.25.10 RPM with urllib3 2.6.3,
  the newest release awscli-2 accepts and the newest that supports
  Python 3.9. This clears the Docker Scout findings against 1.25.10.
  Four HIGH findings fixed only in urllib3 2.7.0/2.8.0 (which require
  Python 3.10+) are reviewed entries in `.scoutignore`, `.trivyignore`,
  and `.grype.yaml`; see SECURITY.md.

### Changed

- Regenerated `build`, `test/run-all`, and `include/logging` from the
  1121-citrus generator: Docker Scout gating now honors `.scoutignore`
  and `.scout.vex.json`, the graudit advisory scanner is removed, the
  Trivy DB download is retried a fixed number of times, `test/run-all`
  runs bats recursively, and logging gains an optional `LOG_FILE`.

## [1.1.9] - 2026-11-15

### Security

- Pinned the base image to `aws-backup-base` 1.2.3 by multi-arch index
  digest (`sha256:dc4c176e...b2b14852`) instead of `:latest`, so publishing
  a new base image cannot change what a commit builds. 1.2.3 carries Go
  1.27.4 `supercronic`, clearing the Docker Scout-only CVE-2026-97054
  finding from the overwritten base layer. A static test enforces the pin.
- Added `--releasever=latest` to the image's `dnf upgrade` and
  `dnf install`. AL2023 locks `dnf` to the base image's release, so the
  image could not reach the fixed `glibc`, `rpm`/`python3-rpm`, and
  `sqlite-libs` builds. This resolves all 39 gating Trivy HIGH findings
  (CVE-2026-86805, CVE-2026-103242, CVE-2026-84837, CVE-2026-95519,
  CVE-2026-95520, CVE-2026-95521, CVE-2026-119371, CVE-2026-119372,
  CVE-2026-119373, CVE-2026-119375, CVE-2026-119376, CVE-2026-119378)
  without requiring a new `aws-backup-base` image.
- Removed all 19 `.trivyignore` entries and 8 of the 9 `.grype.yaml`
  entries, because the fixed RPMs are now installed. The `urllib3`
  GHSA-q2q7-5pp4-w6pg (CVE-2021-33503) entry remains: AL2023 rates it
  "Not Affected", and `python3-urllib3` is required by `awscli-2`.
- Added a `supercronic-builder` stage (`golang:1.27.4-alpine`,
  `GOTOOLCHAIN=local`) so `supercronic` no longer inherits the base
  image's Go 1.27.3 stdlib, resolving Grype finding GO-2026-6859.
- Added static Dockerfile tests for the `--releasever=latest` flag and
  the patched supercronic build stage.

### Fixed

- Restored the AWS CLI, which 1.1.8 shipped without, so `aws s3 sync`
  could not run. `dnf remove python3-setuptools` also removed
  `awscli-2`, which requires setuptools through `python3-ruamel-yaml`.
  setuptools is now removed with `rpm -e --nodeps`, as in
  `pg-volume-backup`. The Dockerfile runs `aws --version` so the build
  fails if the CLI goes missing, and static tests keep both in place.

## [1.1.8] - 2026-10-28

### Fixed

- Fixed a Trivy gating failure on `ca-certificates` CVE-2026-113470 and
  CVE-2026-114406. Both were already tracked in `.grype.yaml`/
  `SECURITY.md` under ALAS2023-2026-3306, but `.trivyignore` never
  received the corresponding entries, so Trivy (the only scanner this
  build actually gates on) failed where Grype passed. Re-verified via
  `dnf list --showduplicates ca-certificates` against
  `1121citrus/aws-backup-base:1.2.2`: neither `.0.4` nor `.0.5` is on
  the AL2023 mirror yet. Added both CVEs to `.trivyignore` and updated
  the `SECURITY.md` table to list both fix versions.

- Bumped the base image to `aws-backup-base:1.2.2` (2026-10-28 AL2023
  digest refresh) and added a `dnf upgrade -y --quiet` step to this
  image's own Dockerfile (previously it only ran `dnf install` for its
  added packages, so packages inherited unchanged from the base image
  never picked up newer AL2023 micro-releases at this image's own build
  time).
- Removed `perl`/`perl-*`, `python3-pygments`,
  `python3-setuptools(-wheel)`, `python3.12-setuptools`,
  `python3.12-pip(-wheel)`, and `python3-pip-wheel` from the image
  entirely: confirmed via `rpm -q --whatrequires` that none has a
  runtime dependent, and via `grep` that nothing in `src/`/`include/`/
  `test/` invokes python, pip, perl, or pygments (`aws s3 sync` and the
  cron/healthcheck scripts never needed them). This dropped Grype/Scout
  findings from 351 (0 CRITICAL, 92 HIGH, 255 MEDIUM, 4 LOW) across 70
  packages to 35 (0 CRITICAL) across 13 packages, with no test or smoke
  regressions.
- Resynchronized `.trivyignore` and `.grype.yaml` with the current,
  fully-removal-adjusted scan baseline: replaced the single stale
  `CVE-2026-14456` entry (resolved by the base image refresh) with the
  11 HIGH/MEDIUM AL2023 repo-mirror-propagation-gap CVEs confirmed via
  `dnf list --showduplicates` to have no matching RPM build yet, and
  dropped every Alpine-era / vendored-dead-code entry that no longer
  matches anything in this AL2023 image (the packages those entries
  targeted were either migrated away in v1.0.7 or removed above).
  Verified a clean Trivy scan (0 findings) and a clean Grype scan ("No
  vulnerabilities found") against the final image.
- Documented the remaining `python3-urllib3` findings in `SECURITY.md`:
  confirmed via `rpm -q --changelog python3-urllib3` that
  CVE-2025-66471, CVE-2025-66418, CVE-2026-21441, CVE-2026-44431, and
  CVE-2026-97689 are AL2023 backport-applied false positives (the
  package's version string predates upstream's numbering, which the
  scanners match on), while CVE-2021-33503, CVE-2023-43804, and
  CVE-2024-37891 remain genuinely unpatched and are accepted as
  residual risk (this library is a hard runtime dependency of
  `awscli-2`, pinned by its RPM to `<= 2.6.3`, and is only ever used
  against AWS's own endpoints).

## [1.1.7] - 2026-09-03

### Changed

- Updated `cryptography` to `>=50.0.1` and `wheel` to `>=0.48.0`.

### Fixed

- Resynchronized `.trivyignore` with the refreshed `aws-backup-base`
  1.2.1 image, removing resolved AL2023 findings and retaining only
  `CVE-2026-14456`, which has no available AL2023 package fix.
- Verified the image build and gating Trivy scan pass against
  `aws-backup-base:1.2.1`.

## [1.1.6] - 2026-07-24

### Fixed

- Actually release the `CRON_EXPRESSION` environment-variable scheduler-mode
  fallback that has been present and tested in `src/ha-offsite-backups`
  (`_cron_expression_from_env`, `test/02-ha-offsite-backups.bats`: "CRON_EXPRESSION
  env var implies scheduler mode") since a prior scaffold-generated commit,
  but was never actually shipped: the `1121citrus/ha-offsite-backups:1.1.5`
  image published to the registry was built from a commit that predates
  this fix and no longer exists anywhere in this repository's history (its
  baked-in `GIT_COMMIT` does not resolve even after a full fetch) -- the
  `v1.1.5` git tag was evidently moved forward at some point after that
  image was built and published, without a corresponding rebuild/republish.
  `Dockerfile`'s `ENTRYPOINT` calls `ha-offsite-backups` directly (not
  `src/startup`, which always forces `--cron` and would break the
  documented one-shot CLI-mode usage), so a container relying solely on
  `CRON_EXPRESSION` in its environment -- as every compose caller in the
  1121-citrus fleet does, none of them pass `--cron` explicitly -- fell
  back to CLI mode with no fallback in the actually-published image:
  it ran one sync and exited immediately.  Combined with `restart:
  unless-stopped`, this manifested as a continuous restart loop rather
  than a resident scheduler -- confirmed live on citrus-2's
  `home-assistant-backup` service today: each cycle's sync succeeded
  (real data reached S3), but the container never settled into a
  steady running state and racked up dozens of restarts within minutes.
  No source change was needed -- `version.txt` bump and this entry are
  the actual fix, so the next image build carries the code that was
  already sitting untested-in-production on `dev`/`staging`.

## [1.1.5] - 2026-07-21

### Fixed

- `src/healthcheck`: replaced the hardcoded one-hour success-marker
  freshness window with a configurable `HEALTHCHECK_MAX_AGE_SECONDS`
  (default 48 hours), and added a short startup-grace check
  (`HEALTHCHECK_STARTUP_FILE`/`HEALTHCHECK_STARTUP_GRACE_SECONDS`,
  default 900s) for the gap before the first real run completes.
  Previously any schedule coarser than hourly (this image's actual
  production default is every 15 minutes, but `rotate-backups`'
  every-8-hours and `docs-rotate`'s daily schedule in the same fleet
  hit the identical bug) made the container flip `unhealthy` between
  successful runs — confirmed live on citrus-2, where three sibling
  backup/rotate containers across two apps sat unhealthy for 9+ hours
  despite working correctly.
- `src/ha-offsite-backups`'s `run_scheduler()`: touches the startup
  marker immediately on entering scheduler mode, and runs one real
  sync immediately after installing the crontab but before handing off
  to `supercronic`, so a freshly deployed container gets a genuine
  success marker within minutes instead of waiting for the first
  scheduled run — which could be hours away. A failed immediate run is
  logged but does not block the scheduler hand-off.
- `test/06-healthcheck.bats`: fixed tests referencing a stale
  `CRONJOB_RUN_MARKER` env var that the script has never actually read
  (it reads `HEALTHCHECK_SUCCESS_FILE`); the "healthy path" test was
  silently failing on `dev` before this fix.

## [1.1.4] - 2026-07-12

### Fixed

- Grant `permissions.contents: write` in `.github/workflows/ci.yml` so
  `shared-github-workflows/.github/workflows/pipeline.yml@v1` validates
  successfully; this resolves GitHub Actions `startup_failure` caused by
  insufficient caller permissions for the reusable workflow's `promote`
  job declaration.

## [1.1.3] - 2026-07-12

### Changed

- Regenerate `test/run-all` under generator control and update CI caller
  workflow wiring to the shared `pipeline.yml@v1` template.
- Canonicalize shared shell helpers under `include/common-functions` and
  keep `src/include/common-functions` as a compatibility shim.
- Update container packaging to copy `include/common-functions` into
  `/usr/local/include/common-functions`.

### Security

- Bump `cryptography` floor in `requirements.txt` from `>=48.0.1` to
  `>=49.0.0`.
- Bump `actions/checkout` in gitleaks CI workflow from `v6.0.3` to
  `v7.0.0`.

## [1.1.2] - 2026-06-10

### Security

- Suppress gnutls CVE-2026-33845 and libsolv CVE-2026-48863,
  CVE-2026-48864, CVE-2026-9149, CVE-2026-9150 in `.trivyignore` — fix
  packages exist in Trivy DB but are not yet published to AL2023 DNF
  repositories; gnutls and libsolv added to Dockerfile `dnf install` step
  to auto-apply the fix once the repo publishes them
- Bump cryptography floor from `>=48.0.0` to `>=48.0.1` in
  `requirements.txt` (Dependabot PR #11)
- Apply actions/checkout 6.0.2→6.0.3 in CI workflows (Dependabot PR #10)

## [1.1.1] - 2026-05-23

### Security

- Clear `.trivyignore` — all previously accepted HIGH CVEs are now resolved
  by aws-backup-base v1.1.3: the AL2023 digest refresh landed package fixes
  for glibc (CVE-2026-4046), python3.12 (CVE-2026-3644, CVE-2026-4224,
  CVE-2026-4786, CVE-2026-6100), and python3.12-pip (CVE-2026-3219,
  CVE-2026-6357); supercronic is now compiled from source with
  `golang:1.26.3-alpine`, resolving CVE-2026-33811, CVE-2026-33814,
  CVE-2026-39820, CVE-2026-39836, and CVE-2026-42499
- Update `SECURITY.md` to reflect zero open HIGH/CRITICAL CVEs and move all
  previously accepted CVEs to the remediated table

### Changed

- Raise the minimum `zipp` requirement from `>=3.23.1` to `>=4.1.0` in
  `requirements.txt` to address the Dependabot update
- Update `SECURITY.md` remediation history to reflect the `zipp>=4.1.0`
  floor and refresh the last-updated date

## [1.1.0] - 2026-05-23

### Added

- Add advisory stages for metrics, security posture, and code churn in
  `build` (stages 5f, 5g, 5h)

### Changed

- Raise dependency floors to `cryptography>=48.0.0` and `urllib3>=2.7.0`
- Refresh `SECURITY.md` with current open/remediated vulnerability status

### Fixed

- Add newly reported HIGH CVEs to `.trivyignore` until upstream packages
  publish fixes

## [1.0.9] - 2026-05-03

### Added

- Add Gitleaks secret-scanning CI workflow (`.github/workflows/gitleaks-ci.yml`)
- Add `--advise gitleaks` option to `build` for local Gitleaks advisory scans

### Changed

- Bump tool image pins: Grype `v0.87.0` → `v0.112.0`, Hadolint `v2.12.0` →
  `v2.14.0`, Shellcheck `v0.10.0` → `v0.11.0`, Trivy `0.62.1` → `0.70.0`
- Filter Dive inefficient-file entries smaller than 1 MB from advisory output;
  threshold is configurable via `DIVE_MIN_WASTED_BYTES` (default `1000000`)

## [1.0.8] - 2026-05-01

### Fixed

- Mount `.trivyignore` into the Trivy container (`build` and
  `test/staging`) so unfixed AL2023 CVEs are suppressed correctly;
  without the mount the ignore file was silently skipped and the
  gating scan failed
- Add `.trivyignore` entries for CVE-2026-4046 (glibc) and
  CVE-2026-3644, CVE-2026-4224, CVE-2026-4786, CVE-2026-6100
  (python3/cpython) — fix versions identified by Trivy but not yet
  available in the AL2023 package repositories
- Fix SC2140 (unescaped quotes in echo) in `test/staging`
- Convert hard `s3:CreateBucket` failure in `test_staging_sync_e2e`
  to a skip when the permission is unavailable

## [1.0.7] - 2026-04-27

### Changed

- Migrate base image from Alpine to Amazon Linux 2023 (AL2023); replace
  Alpine package manager (`apk`) with `dnf`; switch runtime packages to
  AL2023 equivalents (`awscli-2`, `gnupg2`, `shadow-utils`, etc.)
- Pin `shared-github-workflows` CI ref from `@main` to `@v1`
- Bump pip minimum constraints: `cryptography>=47.0.0`,
  `jaraco-context>=6.1.2`, `wheel>=0.47.0`, `zipp>=3.23.1`
- Switch Dependabot schedule from weekly to daily so updates appear before
  a release rather than forcing a patch bump on top of a freshly tagged main

## [1.0.0] - 2026-03-23

### Added
- Initial release

[Unreleased]: https://github.com/1121citrus/ha-offsite-backups/compare/v1.1.14...HEAD
[1.1.14]: https://github.com/1121citrus/ha-offsite-backups/compare/v1.1.13...v1.1.14
[1.1.13]: https://github.com/1121citrus/ha-offsite-backups/compare/v1.1.12...v1.1.13
[1.1.12]: https://github.com/1121citrus/ha-offsite-backups/compare/v1.1.11...v1.1.12
[1.1.11]: https://github.com/1121citrus/ha-offsite-backups/compare/v1.1.10...v1.1.11
[1.1.10]: https://github.com/1121citrus/ha-offsite-backups/compare/v1.1.9...v1.1.10
[1.1.9]: https://github.com/1121citrus/ha-offsite-backups/compare/v1.1.8...v1.1.9
[1.1.8]: https://github.com/1121citrus/ha-offsite-backups/compare/v1.1.7...v1.1.8
[1.1.7]: https://github.com/1121citrus/ha-offsite-backups/compare/v1.1.6...v1.1.7
[1.1.6]: https://github.com/1121citrus/ha-offsite-backups/compare/v1.1.5...v1.1.6
[1.1.5]: https://github.com/1121citrus/ha-offsite-backups/compare/v1.1.4...v1.1.5
[1.1.4]: https://github.com/1121citrus/ha-offsite-backups/compare/v1.1.3...v1.1.4
[1.1.3]: https://github.com/1121citrus/ha-offsite-backups/compare/v1.1.2...v1.1.3
[1.1.2]: https://github.com/1121citrus/ha-offsite-backups/compare/v1.1.1...v1.1.2
[1.1.1]: https://github.com/1121citrus/ha-offsite-backups/compare/v1.1.0...v1.1.1
[1.1.0]: https://github.com/1121citrus/ha-offsite-backups/compare/v1.0.9...v1.1.0
[1.0.9]: https://github.com/1121citrus/ha-offsite-backups/compare/v1.0.8...v1.0.9
[1.0.8]: https://github.com/1121citrus/ha-offsite-backups/compare/v1.0.7...v1.0.8
[1.0.7]: https://github.com/1121citrus/ha-offsite-backups/compare/v1.0.6...v1.0.7
[1.0.0]: https://github.com/1121citrus/ha-offsite-backups/releases/tag/1.0.0
