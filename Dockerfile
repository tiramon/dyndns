FROM php:8.5-apache

# Pin the upstream source independently of the PHP base image.
ADD --checksum=sha256:5f3aa3e131a4281593d60ef55ce88f1474140c50735ca5d4c38a661a21f6fd93 \
    https://github.com/woehrl/hetzner-dyndns/archive/43e07ba0fdff03b02311a878311c54517591d303.tar.gz /tmp/bridge.tar.gz

RUN php -r 'exit(extension_loaded("curl") && extension_loaded("sqlite3") ? 0 : 1);' \
    && tar -xzf /tmp/bridge.tar.gz --strip-components=1 -C /var/www/html \
    && rm /tmp/bridge.tar.gz \
    && mkdir -p /var/lib/dyndns \
    && chown www-data:www-data /var/lib/dyndns \
    && a2enmod rewrite \
    && sed -i 's/access.log combined/access.log noquery/' /etc/apache2/sites-available/000-default.conf

COPY apache-logging.conf /etc/apache2/conf-available/dyndns-logging.conf
COPY php-security.ini /usr/local/etc/php/conf.d/dyndns-security.ini
COPY config/hetzner_dyndns.config.php /var/www/html/hetzner_dyndns.config.php
RUN chown -R root:root /var/www/html \
    && chmod 755 /var/www/html \
    && a2enconf dyndns-logging

