#!/usr/bin/env bash

# Copyright (c) 2021-2026 community-scripts ORG
# Author: davorornik
# License: MIT | https://github.com/community-scripts/DevScripts/raw/main/LICENSE
# Source: https://github.com/jorani/jorani

source /dev/stdin <<<"$FUNCTIONS_FILE_PATH"
color
verb_ip6
catch_errors
setting_up_container
network_check
update_os

msg_info "Installing Dependencies"
$STD apt install -y \
  nginx \
  unzip
msg_ok "Installed Dependencies"

setup_mariadb
MARIADB_DB_NAME="jorani" MARIADB_DB_USER="jorani" MARIADB_DB_CREDS_FILE="/opt/jorani.env" setup_mariadb_db

PHP_VERSION="8.4" PHP_FPM="YES" PHP_MODULE="gd,ldap,zip,mysql,xml,mbstring,curl" setup_php
PHP_SOCK=$(get_php_fpm_socket)

fetch_and_deploy_gh_release "jorani" "jorani/jorani" "prebuild" "latest" "/opt/jorani" "jorani-*.zip"

msg_info "Configuring Jorani"
mariadb "jorani" </opt/jorani/legacy/sql/init/jorani.sql
# Jorani reads its settings with getenv(); keeping them in nginx leaves the app folder untouched by updates
cat <<EOF >/etc/nginx/jorani-env.conf
fastcgi_param CI_ENV production;
fastcgi_param MYSQL_HOST localhost;
fastcgi_param MYSQL_USER jorani;
fastcgi_param MYSQL_PASSWORD "${MARIADB_DB_PASS}";
fastcgi_param MYSQL_DATABASE jorani;
fastcgi_param ENC_KEY "$(random_password 32)";
fastcgi_param SMTP_HOST localhost;
fastcgi_param SMTP_PORT 25;
EOF
chmod 600 /etc/nginx/jorani-env.conf
chown -R www-data:www-data /opt/jorani
msg_ok "Configured Jorani"

msg_info "Configuring Nginx"
cat <<EOF >/etc/nginx/sites-available/jorani
map \$http_x_forwarded_proto \$fwd_https {
    default off;
    https on;
}

server {
    listen 80 default_server;
    server_name _;
    root /opt/jorani;
    index index.php;
    client_max_body_size 64M;

    # the release ships .env, .git and docker files in the web root
    location ~ /\. {
        deny all;
    }

    location / {
        try_files \$uri \$uri/ /index.php?\$query_string;
    }

    location ~ \.php(/|\$) {
        fastcgi_split_path_info ^(.+\.php)(/.*)\$;
        include fastcgi_params;
        include /etc/nginx/jorani-env.conf;
        fastcgi_pass unix:${PHP_SOCK};
        fastcgi_param SCRIPT_FILENAME \$document_root\$fastcgi_script_name;
        fastcgi_param PATH_INFO \$fastcgi_path_info;
        fastcgi_param HTTPS \$fwd_https;
    }
}
EOF
nginx_enable_site "jorani"
msg_ok "Configured Nginx"

motd_ssh
customize
cleanup_lxc
