FROM ubuntu:22.04

# Prevent timezone prompts during apt install
ENV DEBIAN_FRONTEND=noninteractive

# mysql-client-8.0 gives us the real MySQL 8.0 mysqldump and mysql tools
# curl is more reliable than ping for internet connectivity checks in Docker
RUN apt-get update -qq && apt-get install -y -qq \
    mysql-client-8.0 \
    curl \
    bash \
    && rm -rf /var/lib/apt/lists/*

COPY sync-to-cloud.sh /sync-to-cloud.sh
RUN chmod +x /sync-to-cloud.sh

CMD ["bash", "-c", "echo 'Sync agent ready'; sleep 60; while true; do /sync-to-cloud.sh; sleep 21600; done"]