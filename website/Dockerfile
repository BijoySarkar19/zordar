# The ZORDAR website in a small web server, on port 8080.
FROM nginxinc/nginx-unprivileged:1.29-alpine
LABEL maintainer="ZORDAR contributors" \
      org.opencontainers.image.title="ZORDAR website" \
      org.opencontainers.image.description="The landing page and download page of ZORDAR, an open-source AR laser tag game for phones" \
      org.opencontainers.image.source="https://github.com/BijoySarkar19/zordar" \
      org.opencontainers.image.url="https://github.com/BijoySarkar19/zordar" \
      org.opencontainers.image.version="0.3.0" \
      org.opencontainers.image.revision="" \
      org.opencontainers.image.created="" \
      org.opencontainers.image.licenses="Apache-2.0 AND CC-BY-4.0"
COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY landing /srv/website
EXPOSE 8080
