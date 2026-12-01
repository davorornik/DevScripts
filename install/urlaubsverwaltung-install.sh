#!/usr/bin/env bash

# Copyright (c) 2021-2026 community-scripts ORG
# Author: davorornik
# License: MIT | https://github.com/community-scripts/DevScripts/raw/main/LICENSE
# Source: https://github.com/urlaubsverwaltung/urlaubsverwaltung

source /dev/stdin <<<"$FUNCTIONS_FILE_PATH"
color
verb_ip6
catch_errors
setting_up_container
network_check
update_os

msg_info "Installing Dependencies"
$STD apt install -y unzip
msg_ok "Installed Dependencies"

PG_VERSION="18" setup_postgresql
PG_DB_NAME="urlaubsverwaltung" PG_DB_USER="urlaubsverwaltung" PG_DB_CREDS_FILE="/opt/urlaubsverwaltung.env" setup_postgresql_db

JAVA_VERSION="25" setup_java

fetch_and_deploy_gh_release "urlaubsverwaltung" "urlaubsverwaltung/urlaubsverwaltung" "singlefile" "latest" "/opt/urlaubsverwaltung" "urlaubsverwaltung-*.jar"

msg_info "Configuring Urlaubsverwaltung"
cat <<EOF >>/opt/urlaubsverwaltung.env
SPRING_DATASOURCE_URL=jdbc:postgresql://localhost:5432/urlaubsverwaltung
SPRING_DATASOURCE_USERNAME=urlaubsverwaltung
SPRING_DATASOURCE_PASSWORD=${PG_DB_PASS}
SPRING_SECURITY_OAUTH2_CLIENT_PROVIDER_OIDC_ISSUER_URI=https://CHANGE-ME/realms/CHANGE-ME
SPRING_SECURITY_OAUTH2_CLIENT_REGISTRATION_OIDC_CLIENT_ID=CHANGE-ME
SPRING_SECURITY_OAUTH2_CLIENT_REGISTRATION_OIDC_CLIENT_SECRET=CHANGE-ME
SPRING_SECURITY_OAUTH2_CLIENT_REGISTRATION_OIDC_SCOPE=openid,profile,email
SERVER_FORWARD_HEADERS_STRATEGY=framework
SPRING_MAIL_HOST=localhost
SPRING_MAIL_PORT=25
UV_MAIL_FROM=urlaubsverwaltung@localhost
UV_MAIL_REPLYTO=urlaubsverwaltung@localhost
UV_MAIL_APPLICATION_URL=http://${LOCAL_IP}:8080
UV_CALENDAR_ORGANIZER=urlaubsverwaltung@localhost
EOF
chmod 600 /opt/urlaubsverwaltung.env
msg_ok "Configured Urlaubsverwaltung"

msg_info "Creating Service"
cat <<EOF >/etc/systemd/system/urlaubsverwaltung.service
[Unit]
Description=Urlaubsverwaltung
After=network.target postgresql.service
Wants=postgresql.service

[Service]
Type=simple
WorkingDirectory=/opt/urlaubsverwaltung
EnvironmentFile=/opt/urlaubsverwaltung.env
ExecStart=$(command -v java) -jar /opt/urlaubsverwaltung/urlaubsverwaltung
Restart=on-failure
RestartSec=5

[Install]
WantedBy=multi-user.target
EOF
systemctl enable -q --now urlaubsverwaltung
msg_ok "Created Service"

motd_ssh
customize
cleanup_lxc
