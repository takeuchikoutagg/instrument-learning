# syntax=docker/dockerfile:1
# 本番用の箱（設計書3章・13章）。画面（React）をビルドして Rails の中に入れ、1つの箱にする。
# 画面と API を同じドメインから配信するため（要件9章）。
#
#   作り方：docker build -t instrument-learning .
#   開発では使わない（開発は docker-compose.yml と backend/Dockerfile.dev）

ARG RUBY_VERSION=3.4.13

# ---------------------------------------------------------------
# 1. 画面（React）をビルドする
# ---------------------------------------------------------------
FROM node:22-slim AS frontend
WORKDIR /frontend
COPY frontend/package.json frontend/package-lock.json ./
RUN npm ci
COPY frontend/ ./
RUN npm run build

# ---------------------------------------------------------------
# 2. 実行用の土台（このあとの段階で共通に使う）
# ---------------------------------------------------------------
FROM ruby:${RUBY_VERSION}-slim AS base
WORKDIR /rails

# libvips：プロフィール画像の作り直し、postgresql-client：DB との接続、curl：動いているかの確認、
# jemalloc：Ruby のメモリの使い方を良くする（Rails の標準の作り方と同じ）
# 土台（ruby の公式の箱）に入っている OS の部品も、弱点が直った最新の版にする（apt-get upgrade）
RUN apt-get update -qq && \
    apt-get upgrade -y --no-install-recommends && \
    apt-get install --no-install-recommends -y curl libjemalloc2 libvips postgresql-client && \
    ln -s /usr/lib/$(uname -m)-linux-gnu/libjemalloc.so.2 /usr/local/lib/libjemalloc.so && \
    rm -rf /var/lib/apt/lists /var/cache/apt/archives

ENV RAILS_ENV=production \
    BUNDLE_DEPLOYMENT=1 \
    BUNDLE_PATH=/usr/local/bundle \
    BUNDLE_WITHOUT="development:test" \
    LD_PRELOAD=/usr/local/lib/libjemalloc.so

# ---------------------------------------------------------------
# 3. Gem を入れる（ここで使う道具は、最終的な箱には入れない）
# ---------------------------------------------------------------
FROM base AS build
RUN apt-get update -qq && \
    apt-get install --no-install-recommends -y build-essential git libpq-dev libyaml-dev pkg-config && \
    rm -rf /var/lib/apt/lists /var/cache/apt/archives

COPY backend/Gemfile backend/Gemfile.lock ./
RUN bundle install && \
    rm -rf ~/.bundle/ "${BUNDLE_PATH}"/ruby/*/cache "${BUNDLE_PATH}"/ruby/*/bundler/gems/*/.git && \
    bundle exec bootsnap precompile --gemfile

COPY backend/ ./
RUN bundle exec bootsnap precompile app/ lib/

# ---------------------------------------------------------------
# 4. 最終的な箱
# ---------------------------------------------------------------
FROM base

COPY --from=build "${BUNDLE_PATH}" "${BUNDLE_PATH}"
COPY --from=build /rails /rails

# ビルドした画面を入れる。index.html は public/ ではなく spa/ に置く
# （public/ のファイルは1年間キャッシュされるので、新しい版がすぐに反映されなくなるため。FrontendController が返す）
COPY --from=frontend /frontend/dist/ /rails/public/
RUN mkdir -p /rails/spa && mv /rails/public/index.html /rails/spa/index.html

# 管理者（root）ではなく、専用のユーザーで動かす（万一乗っ取られても被害を小さくするため）
RUN groupadd --system --gid 1000 rails && \
    useradd rails --uid 1000 --gid 1000 --create-home --shell /bin/bash && \
    mkdir -p db log storage tmp/pids && \
    chown -R rails:rails db log storage tmp
USER 1000:1000

# 起動したら、DB の準備・器具の取り込み・サンプルユーザーの作成をしてからサーバーを立ち上げる（bin/docker-entrypoint）
ENTRYPOINT ["/rails/bin/docker-entrypoint"]
EXPOSE 3000
CMD ["./bin/rails", "server", "-b", "0.0.0.0", "-p", "3000"]
