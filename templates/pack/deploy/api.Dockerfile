# Railway <handle>-api, built from this pack: platform api/ at /app, this pack at /app/tenant-pack.

# Stage 1: the screen map (platform screens + this pack's plugin/ui/screens.ts) is a build
# output, not committed (platform docs/SCREEN_MAP.md). The manifests import types only, so
# tsx alone runs the platform's generator; no pnpm install.
FROM node:22-bookworm-slim AS screen-map
RUN apt-get update \
  && apt-get install -y --no-install-recommends git openssh-client ca-certificates \
  && rm -rf /var/lib/apt/lists/*
ARG YESHUMAN_PLATFORM_REPO=yeshuman-io/yeshuman
ARG YESHUMAN_PLATFORM_REF=""
ARG YESHUMAN_PLATFORM_SSH_KEY=""
ARG YESHUMAN_PLATFORM_TOKEN=""
ARG RAILWAY_GIT_COMMIT_SHA=""
COPY deploy/clone-platform.sh deploy/platform-ref* /tmp/
RUN echo "pack ${RAILWAY_GIT_COMMIT_SHA}" \
  && sh /tmp/clone-platform.sh /tmp/platform /tmp/platform-ref
COPY . /pack
RUN mkdir -p /pack/config \
  && if [ -f /pack/plugin/ui/screens.ts ]; then \
       cd /tmp/platform/ui \
       && TENANT_ROOT=/pack npx --yes tsx@4.21.0 --tsconfig tsconfig.app.json scripts/build-screen-map.ts; \
     fi

# Stage 2: this pack's Storybook (platform style guide and components, then the pack's own),
# served by the API at /storybook/ to Platform and Developer people (platform apps/system/
# storybook.py). Built for staging and PR environments only: production, and a build outside
# Railway, get an empty folder and the API serves none. A failed build only skips it.
FROM node:22-bookworm-slim AS storybook
RUN apt-get update \
  && apt-get install -y --no-install-recommends git openssh-client ca-certificates \
  && rm -rf /var/lib/apt/lists/*
RUN corepack enable
ARG YESHUMAN_PLATFORM_REPO=yeshuman-io/yeshuman
ARG YESHUMAN_PLATFORM_REF=""
ARG YESHUMAN_PLATFORM_SSH_KEY=""
ARG YESHUMAN_PLATFORM_TOKEN=""
ARG RAILWAY_GIT_COMMIT_SHA=""
ARG RAILWAY_ENVIRONMENT_NAME=""
COPY deploy/clone-platform.sh deploy/platform-ref* /tmp/
COPY . /pack
ENV NODE_OPTIONS=--max-old-space-size=4096
RUN mkdir -p /storybook \
  && case "${RAILWAY_ENVIRONMENT_NAME}" in \
       ""|production) echo "storybook: not built for '${RAILWAY_ENVIRONMENT_NAME:-local}'" ;; \
       *) handle="$(sed -n 's/^handle:[[:space:]]*//p' /pack/yeshuman.yaml | head -1 | tr -d "\"' ")" \
          && echo "pack ${RAILWAY_GIT_COMMIT_SHA}" \
          && sh /tmp/clone-platform.sh /tmp/platform /tmp/platform-ref \
          && cd /tmp/platform/ui \
          && { TENANT_ROOT=/pack pnpm install --frozen-lockfile \
               && TENANT_ROOT=/pack VITE_CLIENT_CONFIG="${handle}" pnpm build-storybook \
               && cp -a "storybook-static-${handle}/." /storybook/ \
               || echo "storybook: build failed, the API deploys without it"; } ;; \
     esac

# Stage 3: the API.
FROM python:3.13-slim-bookworm

RUN apt-get update \
  && apt-get install -y --no-install-recommends \
    git openssh-client ca-certificates \
    libpango-1.0-0 libpangocairo-1.0-0 libglib2.0-0 libgdk-pixbuf-2.0-0 libffi-dev \
    shared-mime-info fonts-dejavu-core gdal-bin \
  && rm -rf /var/lib/apt/lists/*

ARG YESHUMAN_PLATFORM_REPO=yeshuman-io/yeshuman
# Empty unless the service sets it (staging: "staging"); then deploy/platform-ref decides.
ARG YESHUMAN_PLATFORM_REF=""
ARG YESHUMAN_PLATFORM_SSH_KEY=""
ARG YESHUMAN_PLATFORM_TOKEN=""
# Changes on every pack commit, so each pack build re-clones the platform ref.
ARG RAILWAY_GIT_COMMIT_SHA=""

COPY deploy/clone-platform.sh deploy/platform-ref* /tmp/
RUN echo "pack ${RAILWAY_GIT_COMMIT_SHA}" \
  && sh /tmp/clone-platform.sh /tmp/platform /tmp/platform-ref \
  && mkdir -p /app \
  && cp -a /tmp/platform/api/. /app/ \
  && rm -rf /tmp/platform /tmp/clone-platform.sh /tmp/platform-ref

WORKDIR /app
ENV UV_PROJECT_ENVIRONMENT=/opt/venv \
  PATH=/opt/venv/bin:$PATH \
  PYTHONPATH=/app \
  DJANGO_SETTINGS_MODULE=yeshuman.settings \
  TENANT_ROOT=/app/tenant-pack
RUN pip install --no-cache-dir "uv==$(sed -n 's/^uv //p' .tool-versions)" \
  && uv sync --no-dev --frozen

COPY . /app/tenant-pack
# Empty when the pack has no screens.ts; the API then reads the platform's own map.
COPY --from=screen-map /pack/config/ /app/tenant-pack/config/
# Empty outside staging and PR environments; the API then says Storybook is not built here.
COPY --from=storybook /storybook/ /app/storybook/

CMD ["sh", "-c", "daphne -b 0.0.0.0 -p ${PORT:-8000} yeshuman.asgi:application"]
