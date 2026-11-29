FROM nginx:1.27-alpine

# Path to the Angular build output, relative to the repo root
ARG DIST_PATH=dist/angular-unit-testing-examples

COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY ${DIST_PATH} /usr/share/nginx/html

EXPOSE 80
CMD ["nginx", "-g", "daemon off;"]