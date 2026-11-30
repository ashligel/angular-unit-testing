FROM nginx:1.27-alpine

ARG BUILD_VERSION=dev
ARG COMMIT_SHA=unknown
LABEL org.opencontainers.image.version=$BUILD_VERSION \
      org.opencontainers.image.revision=$COMMIT_SHA

ARG DIST_PATH=dist/angular11-testing-examples
COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY ${DIST_PATH} /usr/share/nginx/html

EXPOSE 80
CMD ["nginx", "-g", "daemon off;"]