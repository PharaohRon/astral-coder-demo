# Workspace image with uv, Ruff and ty. Used by the Coder template and by demos/*.sh.
# Pinned on purpose: the demos show how these exact versions behave.
ARG UV_VERSION=0.14.0
ARG RUFF_VERSION=0.17.8
ARG TY_VERSION=1.5.0

FROM ghcr.io/astral-sh/uv:${UV_VERSION} AS uv
FROM ghcr.io/astral-sh/ruff:${RUFF_VERSION} AS ruff
FROM ghcr.io/astral-sh/ty:${TY_VERSION} AS ty

FROM debian:trixie-slim
ARG CODEX_VERSION=0.180.0

RUN apt-get update \
 && apt-get install -y --no-install-recommends \
      bubblewrap ca-certificates curl git less procps sudo \
 && rm -rf /var/lib/apt/lists/*

COPY --from=uv /uv /uvx /usr/local/bin/
COPY --from=ruff /ruff /usr/local/bin/
COPY --from=ty /ty /usr/local/bin/

# Codex CLI, only used for `codex sandbox` (no login or API key needed).
RUN curl -fsSL "https://github.com/openai/codex/releases/download/rust-v${CODEX_VERSION}/codex-$(uname -m)-unknown-linux-musl.tar.gz" \
      | tar -xz -C /tmp \
 && install -m 0755 /tmp/codex-*-unknown-linux-musl /usr/local/bin/codex \
 && rm -f /tmp/codex-*

RUN useradd --create-home --shell /bin/bash --uid 1000 coder \
 && echo 'coder ALL=(ALL) NOPASSWD:ALL' > /etc/sudoers.d/coder

COPY bin/ /usr/local/bin/
# Not stored as dotfiles here because `coder templates push` skips hidden files.
COPY --chown=coder:coder config/codex.toml /home/coder/.codex/config.toml
RUN chmod 0755 /usr/local/bin/uv-cache-budget /usr/local/bin/sync-torch /usr/local/bin/check-project /usr/local/bin/workspace-doctor /usr/local/bin/start-project

# The whole idea in three lines: cache, managed Pythons and projects all live
# under /home/coder, which the template mounts as ONE persistent volume.
ENV UV_CACHE_DIR=/home/coder/.cache/uv \
    UV_PYTHON_INSTALL_DIR=/home/coder/.local/share/uv/python \
    UV_MANAGED_PYTHON=1 \
    PATH=/home/coder/.local/bin:/usr/local/bin:/usr/bin:/bin

USER coder
WORKDIR /home/coder

# Baked into the image, then copied into the volume the first time it is mounted.
RUN uv python install 3.13 && mkdir -p /home/coder/projects
