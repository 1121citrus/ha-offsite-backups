# syntax=docker/dockerfile:1

# Rename Home Assistant backups to ISO-datetime order and sync them to S3.
# Copyright (C) 2025 James Hanlon [mailto:jim@hanlonsoftware.com]
#
# This program is free software: you can redistribute it and/or modify
# it under the terms of the GNU Affero General Public License as published by
# the Free Software Foundation, either version 3 of the License, or
# (at your option) any later version.
#
# This program is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
# GNU Affero General Public License for more details.
#
# You should have received a copy of the GNU Affero General Public License
# along with this program.  If not, see <https://www.gnu.org/licenses/>.

# aws-backup-base 1.2.5 (AL2023 2023.12.20261102, supercronic v0.2.49 built
# with Go 1.27.5), pinned by multi-arch index digest so a new base image
# cannot change what a given commit builds.
ARG BASE_IMAGE=1121citrus/aws-backup-base@sha256:0f51d6804ea9338b1f5ebcef8d2cd9ccc9c225fc5059cb2bd5079d9eaeedac92
ARG PYTHON_VERSION=3.12
ARG VERSION=dev

# ── Supercronic build stage ────────────────────────────────────────────────
# Rebuild supercronic from source so the final image does not depend on the
# Go stdlib that happened to be current when aws-backup-base was pushed.
# GOTOOLCHAIN=local keeps the build on whatever Go ships in the pinned
# builder image; a hardcoded version would silently override the tag.
FROM golang:1.27.5-alpine AS supercronic-builder

ARG SUPERCRONIC_VERSION=v0.2.49

RUN GOTOOLCHAIN=local CGO_ENABLED=0 go install github.com/aptible/supercronic@${SUPERCRONIC_VERSION}

# hadolint ignore=DL3006
FROM ${BASE_IMAGE}

SHELL ["/bin/bash", "-o", "pipefail", "-c"]

# Re-declare build args after FROM so they are visible in the build stage.
ARG PYTHON_VERSION
ENV PYTHON_VERSION=${PYTHON_VERSION}

ARG VERSION
ENV VERSION=${VERSION}

ARG HA_OFFSITE_BACKUPS_VERSION
ENV HA_OFFSITE_BACKUPS_VERSION=${HA_OFFSITE_BACKUPS_VERSION}

ARG GIT_COMMIT=unknown
ARG BUILD_DATE=unknown

LABEL org.opencontainers.image.title="ha-offsite-backups" \
      org.opencontainers.image.description="Rename Home Assistant backups and copy them off site to AWS S3" \
      org.opencontainers.image.url="https://github.com/1121citrus/ha-offsite-backups" \
      org.opencontainers.image.source="https://github.com/1121citrus/ha-offsite-backups" \
      org.opencontainers.image.vendor="1121 Citrus Avenue" \
      org.opencontainers.image.authors="James Hanlon <jim@hanlonsoftware.com>" \
      org.opencontainers.image.licenses="AGPL-3.0-or-later" \
      org.opencontainers.image.version="${VERSION}" \
      org.opencontainers.image.revision="${GIT_COMMIT}" \
      org.opencontainers.image.created="${BUILD_DATE}"

COPY requirements.txt /tmp/
# awscli-2 runs on the system Python 3.9 and depends on python3-urllib3,
# whose latest AL2023 build is 1.25.10. Docker Scout gates that version on
# seven HIGH CVEs. awscli-2's own RPM requirement accepts urllib3 from
# 1.25.4 through 2.6.3, so the RPM is replaced (with `rpm -e --nodeps`,
# for the same reason as setuptools below) by urllib3 2.6.3 from PyPI.
# 2.6.3 is the newest version awscli-2 accepts, and urllib3 2.7.0+ requires
# Python 3.10+. The CVEs fixed only in 2.7.0/2.8.0 are reviewed entries in
# .scoutignore (same approach as mokerlink-backup).
# `aws --version` and the import check below fail the build if the
# replacement breaks the CLI.
ARG AWSCLI_URLLIB3_VERSION=2.6.3
ARG AWSCLI_URLLIB3_VERSION_OLD=1.25.10
# python3-setuptools is removed with `rpm -e --nodeps`, not `dnf remove`:
# awscli-2 requires it through python3-ruamel-yaml, so `dnf remove`
# silently uninstalls the AWS CLI as well. (python3.12-setuptools leaves
# with python3.12-pip.) `aws --version` below fails the build if the CLI
# goes missing again.
# --releasever=latest: AL2023 locks dnf to the release of the image this
# builds on, so a plain `dnf upgrade` cannot reach security fixes published
# after aws-backup-base was last pushed. This keeps the image patched
# without waiting for (or pushing) a new base image.
# DNF_UPGRADE_DATE keys the layer: Docker reuses it from cache while the base
# digest and this instruction are unchanged, which would keep shipping the
# packages from the first build. Bump it when a scan reports an AL2023 fix
# that the previous build did not have (1.1.12 shipped python3-docutils
# 0.16-4.amzn2023.0.2; CVE-2026-144965 is fixed in 0.16-4.amzn2023.0.3).
ARG DNF_UPGRADE_DATE=2026-12-18
# hadolint ignore=DL3041
RUN echo "[INFO] start installing ha-offsite-backups (dnf upgrade ${DNF_UPGRADE_DATE})" \
    && dnf upgrade -y --quiet --releasever=latest \
    && dnf install -y --quiet --releasever=latest \
            findutils \
            gnutls \
            libsolv \
            python${PYTHON_VERSION} \
            python${PYTHON_VERSION}-pip \
            tzdata \
    && echo "[INFO] patching vulnerable transitive dependencies" \
    && python${PYTHON_VERSION} -m pip install --no-cache-dir -r /tmp/requirements.txt \
    && rm /tmp/requirements.txt \
    && echo "[INFO] replacing awscli-2's urllib3 ${AWSCLI_URLLIB3_VERSION_OLD} with ${AWSCLI_URLLIB3_VERSION}" \
    && rpm -e --nodeps python3-urllib3 \
    && python${PYTHON_VERSION} -m pip install --no-cache-dir --no-deps \
            --target /usr/lib/python3.9/site-packages \
            "urllib3==${AWSCLI_URLLIB3_VERSION}" \
    && python3 -c "import urllib3, sys; sys.exit(urllib3.__version__ != '${AWSCLI_URLLIB3_VERSION}')" \
    && echo "[INFO] removing unused packages with no runtime dependents" \
    && dnf remove -y --quiet \
            'perl*' \
            python3-pygments \
            python${PYTHON_VERSION}-pip \
    && echo "[INFO] removing setuptools without its RPM dependents" \
    && rpm -e --nodeps \
            python3-setuptools \
            python3-pip-wheel \
            python3-setuptools-wheel \
            python${PYTHON_VERSION}-pip-wheel \
    && install -d -m 755 \
            /usr/local/share/ha-offsite-backups \
            /var/log/ha-offsite-backups \
    && touch /var/log/ha-offsite-backups/ha-offsite-backups.log \
    && printf '%s\n' "${VERSION}" \
            > /usr/local/share/ha-offsite-backups/version \
    && aws --version \
    && dnf clean all \
    && rm -rf /var/cache/dnf \
    && echo "[INFO] completed installing ha-offsite-backups"

# Create a non-privileged user and pre-create the crontabs directory so the
# service user can write its own crontab without root access.
ARG UID=10001
RUN useradd \
        --create-home --shell /sbin/nologin \
        --uid "${UID}" ha-offsite-backups \
    && install -d -m 755 /var/spool/cron \
    && install -d -m 0755 -o ha-offsite-backups /var/spool/cron/crontabs \
    && chown ha-offsite-backups \
           /var/log/ha-offsite-backups \
           /var/log/ha-offsite-backups/ha-offsite-backups.log

COPY --from=supercronic-builder --chmod=755 /go/bin/supercronic /usr/local/bin/supercronic
COPY --chmod=644 ./include/common-functions /usr/local/include/
COPY --chmod=755 ./src/ha-offsite-backups ./src/healthcheck ./src/startup /usr/local/bin/
RUN mkdir -p /usr/local/share/ha-offsite-backups
COPY --chmod=644 version.txt /usr/local/share/ha-offsite-backups/version

# Numeric uid (the ARG UID default) so a runtime can verify the user is
# not root without reading /etc/passwd (hadolint DL3066).
USER 10001

HEALTHCHECK --interval=60s --timeout=5s --retries=3 CMD ["/usr/local/bin/healthcheck"]

WORKDIR /

ENTRYPOINT ["/usr/local/bin/ha-offsite-backups"]
