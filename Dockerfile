FROM nginx:alpine

EXPOSE 80

ENV BASE_URL=""
# Only for a Jellyfin without the JellyMaktep plugin: the plugin says where JellyBot is, to signed-in users.
ENV JELLYBOT_URL=""
ENV FLADDER_WEBPATH="/"

COPY build/web /usr/share/nginx/html

# Served to anyone: never the local file with its tokens (.dockerignore leaves it out too).
RUN mkdir -p /usr/share/nginx/html/assets/config && \
    rm -f /usr/share/nginx/html/assets/config/config.local.json && \
    chown -R nginx:nginx /usr/share/nginx/html && \
    chown -R nginx:nginx /etc/nginx/conf.d

CMD ["/bin/sh", "-c", \
  "echo \"{\\\"baseUrl\\\": \\\"${BASE_URL:-https://cine.maktep.fr}\\\"${JELLYBOT_URL:+, \\\"jellybotBaseUrl\\\": \\\"$JELLYBOT_URL\\\"}}\" > /usr/share/nginx/html/assets/config/config.json && exec nginx -g 'daemon off;'"]
