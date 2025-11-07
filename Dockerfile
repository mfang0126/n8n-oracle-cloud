FROM node:20-alpine

# Install dependencies for n8n and basic utilities
RUN apk add --no-cache \
    bash \
    curl \
    supervisor \
    git \
    && rm -rf /var/cache/apk/*

# Install n8n globally
RUN npm install -g n8n

# Create app directory
WORKDIR /app

# Copy web app
COPY web/ ./web/

# Install web app dependencies
WORKDIR /app/web
RUN npm install --production

# Copy supervisor config
WORKDIR /app
COPY supervisord.conf /etc/supervisord.conf
COPY start.sh /app/start.sh
RUN chmod +x /app/start.sh

# Expose only web port
EXPOSE 3000

# Start both services with supervisor
CMD ["/usr/bin/supervisord", "-c", "/etc/supervisord.conf"]
