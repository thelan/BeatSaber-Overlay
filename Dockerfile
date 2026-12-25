# Stage 1: compile TypeScript → JavaScript
FROM node:22-alpine AS builder
WORKDIR /build
COPY package.json package-lock.json tsconfig.json ./
COPY js/ ./js/
RUN npm ci && npm run build

# Stage 2: Apache + PHP runtime, unprivileged on port 8080
FROM php:8.4-apache

# mod_expires and mod_headers needed by .htaccess cache rules
RUN a2enmod expires headers rewrite

RUN sed -i 's/^Listen 80$/Listen 8080/' /etc/apache2/ports.conf \
    && sed -i 's/<VirtualHost \*:80>/<VirtualHost *:8080>/' /etc/apache2/sites-available/000-default.conf \
    && printf 'ServerName localhost\nServerTokens Prod\nServerSignature Off\n<Directory /var/www/html>\n\tAllowOverride All\n\tOptions -Indexes\n</Directory>\n' \
        > /etc/apache2/conf-available/overlay.conf \
    && a2enconf overlay \
    && printf 'allow_url_fopen = On\nexpose_php = Off\ndisplay_errors = Off\nlog_errors = On\n' \
        > /usr/local/etc/php/conf.d/overlay.ini

# Only what the site serves
COPY .htaccess index.html ionicons.min.css style.global.css /var/www/html/
COPY fonts/ /var/www/html/fonts/
COPY pictures/ /var/www/html/pictures/
COPY skins/ /var/www/html/skins/
COPY php/*.php /var/www/html/php/
COPY js/libs/ /var/www/html/js/libs/
COPY --from=builder /build/js/*.js /var/www/html/js/

# Writable proxy caches
RUN mkdir -p /var/www/html/php/Cache /var/www/html/php/cache \
    && chown www-data:www-data /var/www/html/php/Cache /var/www/html/php/cache

USER www-data
EXPOSE 8080
