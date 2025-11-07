#!/bin/bash
set -e

# Colors
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

log() { echo -e "${GREEN}[$(date +'%H:%M:%S')]${NC} $1"; }
warn() { echo -e "${YELLOW}[WARN]${NC} $1"; }
error() { echo -e "${RED}[ERROR]${NC} $1"; exit 1; }

# Check arguments
if [ $# -lt 2 ]; then
    error "Usage: $0 DOMAIN EMAIL
Example: $0 example.com admin@example.com"
fi

DOMAIN=$1
EMAIL=$2

# Check VM IP
if [ ! -f .vm-ip ]; then
    error ".vm-ip file not found. Run ./scripts/setup-oci.sh first."
fi

VM_IP=$(cat .vm-ip)
log "Setting up SSL for $DOMAIN on $VM_IP"

# Verify DNS
log "Checking DNS configuration..."
RESOLVED_IP=$(dig +short $DOMAIN @8.8.8.8 | tail -n1)

if [ "$RESOLVED_IP" != "$VM_IP" ]; then
    warn "DNS mismatch!"
    warn "  Domain $DOMAIN resolves to: $RESOLVED_IP"
    warn "  VM IP is: $VM_IP"
    warn ""
    warn "Set your domain's A record to: $VM_IP"
    warn "Wait 5-10 minutes for DNS propagation, then run this script again."
    exit 1
fi

log "DNS configured correctly ✓"

# Install and configure Certbot
log "Installing Certbot and Nginx..."
ssh ubuntu@$VM_IP << EOF
set -e

# Install Nginx and Certbot
sudo apt-get update
sudo apt-get install -y nginx certbot python3-certbot-nginx

# Stop nginx (will configure later)
sudo systemctl stop nginx

# Configure nginx as reverse proxy for web only (port 3000)
sudo tee /etc/nginx/sites-available/default > /dev/null << 'NGINX_CONF'
server {
    listen 80;
    server_name $DOMAIN;

    # Web app (only public service)
    location / {
        proxy_pass http://localhost:3000;
        proxy_http_version 1.1;
        proxy_set_header Upgrade \$http_upgrade;
        proxy_set_header Connection 'upgrade';
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;
        proxy_cache_bypass \$http_upgrade;
    }

    # Note: n8n is NOT exposed publicly
    # It runs internally on localhost:5678 for web app to use
}
NGINX_CONF

# Start nginx
sudo systemctl start nginx
sudo systemctl enable nginx

# Get SSL certificate
sudo certbot --nginx -d $DOMAIN -m $EMAIL --agree-tos --non-interactive --redirect

# Test renewal
sudo certbot renew --dry-run

echo "✅ SSL configured"
EOF

log ""
log "✅ HTTPS setup complete!"
log ""
log "Access your app:"
log "  Web:  https://$DOMAIN"
log ""
log "Note: n8n runs internally (localhost:5678) for web app use only."
log "      It's NOT accessible from internet."
log ""
log "SSL auto-renewal is configured (certbot runs daily)"
