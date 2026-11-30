# syntax=docker/dockerfile:1.7

ARG PHP_IMAGE=php:8.3-fpm-alpine

FROM ${PHP_IMAGE} AS php-base

RUN apk add --no-cache \
        libpq \
        libzip \
        icu-libs \
        libcurl \
        oniguruma \
        libxml2

RUN apk add --no-cache --virtual .build-deps \
        $PHPIZE_DEPS \
        postgresql-dev \
        libzip-dev \
        icu-dev \
        curl-dev \
        oniguruma-dev \
        libxml2-dev \
    && docker-php-ext-install -j"$(nproc)" \
        bcmath \
        curl \
        intl \
        mbstring \
        opcache \
        pdo_pgsql \
        xml \
        zip \
    && apk del .build-deps

WORKDIR /var/www/html

FROM php-base AS vendor

COPY --from=composer:2 /usr/bin/composer /usr/bin/composer

COPY backend/composer.json backend/composer.lock ./

RUN composer install \
    --no-dev \
    --no-interaction \
    --no-progress \
    --prefer-dist \
    --no-scripts \
    --no-autoloader

COPY backend/ ./

RUN composer dump-autoload \
    --no-dev \
    --classmap-authoritative \
    --no-interaction \
    --no-scripts \
    && php artisan package:discover --ansi

FROM php-base AS runtime

ARG VERSION=local
ARG VCS_REF=unknown
LABEL org.opencontainers.image.version=$VERSION org.opencontainers.image.revision=$VCS_REF

WORKDIR /var/www/html

COPY --from=vendor --chown=www-data:www-data /var/www/html /var/www/html

COPY docker/php/www.conf /usr/local/etc/php-fpm.d/zz-docker.conf
RUN apk del tar

COPY scripts/docker/entrypoint.sh /usr/local/bin/task-entrypoint

RUN chmod 0755 /usr/local/bin/task-entrypoint \
    && mkdir -p \
        storage/app/private \
        storage/app/public \
        storage/framework/cache/data \
        storage/framework/sessions \
        storage/framework/views \
        storage/logs \
        bootstrap/cache \
    && chown -R www-data:www-data storage bootstrap/cache

ENV APP_ENV=production \
    APP_DEBUG=false \
    LOG_CHANNEL=stderr \
    LOG_LEVEL=info \
    APP_VERSION=${VERSION} \
    GIT_SHA=${VCS_REF}

USER www-data

EXPOSE 9000

ENTRYPOINT ["task-entrypoint"]
CMD ["php-fpm", "-F"]
