#!/bin/sh
set -eu

cp /etc/nginx/templates/nginx.http.conf.template /etc/nginx/conf.d/default.conf
envsubst '$APK_FILE_NAME $APK_VERSION' \
  < /etc/nginx/templates/index.html.template \
  > /usr/share/nginx/html/index.html

exec nginx -g 'daemon off;'
