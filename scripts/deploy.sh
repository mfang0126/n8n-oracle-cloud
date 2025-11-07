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

# Check VM IP exists
if [ ! -f .vm-ip ]; then
    error ".vm-ip file not found. Run ./scripts/setup-oci.sh first."
fi

VM_IP=$(cat .vm-ip)
log "Deploying to VM: $VM_IP"

# Test SSH connection
log "Testing SSH connection..."
ssh -o StrictHostKeyChecking=no -o ConnectTimeout=10 ubuntu@$VM_IP "echo 'SSH OK'" || \
    error "Cannot SSH to $VM_IP. Check security list allows your IP."

# Install Docker if needed
log "Checking Docker installation..."
DOCKER_INSTALLED=$(ssh ubuntu@$VM_IP "command -v docker" || echo "")

if [ -z "$DOCKER_INSTALLED" ]; then
    log "Installing Docker and Docker Compose..."
    ssh ubuntu@$VM_IP 'bash -s' << 'EOF'
set -e
# Install Docker
curl -fsSL https://get.docker.com -o get-docker.sh
sudo sh get-docker.sh
sudo usermod -aG docker $USER

# Install Docker Compose
sudo curl -L "https://github.com/docker/compose/releases/latest/download/docker-compose-$(uname -s)-$(uname -m)" \
    -o /usr/local/bin/docker-compose
sudo chmod +x /usr/local/bin/docker-compose

# Verify
docker --version
docker-compose --version
EOF
    log "Docker installed. Waiting 5s for group changes..."
    sleep 5
else
    log "Docker already installed"
fi

# Create app directory
log "Creating app directory..."
ssh ubuntu@$VM_IP "mkdir -p ~/app"

# Copy files (exclude web/node_modules to avoid conflicts)
log "Copying project files..."
rsync -avz \
    --exclude 'node_modules' \
    --exclude '.git' \
    --exclude '.next' \
    --exclude '.vm-ip' \
    --exclude 'web/node_modules' \
    -e "ssh -o StrictHostKeyChecking=no" \
    ./ ubuntu@$VM_IP:~/app/

# Copy .env
log "Copying .env file..."
scp .env ubuntu@$VM_IP:~/app/.env

# Update .env with VM IP
log "Updating environment variables..."
ssh ubuntu@$VM_IP << EOF
cd ~/app
# Set N8N_INTERNAL_URL to localhost (inside container)
grep -q "N8N_INTERNAL_URL" .env || echo "N8N_INTERNAL_URL=http://localhost:5678" >> .env
EOF

# Build and start container
log "Building and starting container (this may take 5-10 minutes first time)..."
ssh ubuntu@$VM_IP << 'EOF'
cd ~/app
docker-compose down 2>/dev/null || true
docker-compose build --no-cache
docker-compose up -d
EOF

# Wait for services
log "Waiting for services to start (40s)..."
sleep 40

# Check status
log "Checking container status..."
ssh ubuntu@$VM_IP "cd ~/app && docker-compose ps"

# Validation
log ""
log "✅ Deployment complete!"
log ""
log "Running validation tests..."
log ""

# Run validation
if [ -f ./scripts/validate.sh ]; then
    ./scripts/validate.sh
    VALIDATION_RESULT=$?
    
    if [ $VALIDATION_RESULT -eq 0 ]; then
        log ""
        log "✅ All validation tests passed!"
    else
        warn ""
        warn "⚠️  Some validation tests failed. Review output above."
        warn "    App may still be starting. Wait 60s and run: ./scripts/validate.sh"
    fi
else
    warn "Validation script not found. Skipping automated tests."
    log ""
    log "Manual validation:"
    log "  Web:  http://$VM_IP:3000"
    log "  Test: curl http://$VM_IP:3000/health"
fi

log ""
log "Access your app:"
log "  Web:  http://$VM_IP:3000"
log ""
log "Useful commands:"
log "  View logs:     ssh ubuntu@$VM_IP 'cd ~/app && docker-compose logs -f'"
log "  Restart:       ssh ubuntu@$VM_IP 'cd ~/app && docker-compose restart'"
log "  SSH to VM:     ssh ubuntu@$VM_IP"
log "  Validate:      ./scripts/validate.sh"
log ""
log "Next step: Setup HTTPS with ./scripts/setup-ssl.sh YOUR_DOMAIN YOUR_EMAIL"
