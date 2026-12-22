# Both ZORDAR websites in one small web server.
#   8080: landing page      8081: download page
FROM nginxinc/nginx-unprivileged:1.29-alpine
COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY landing /srv/landing
COPY app /srv/app
EXPOSE 8080 8081
