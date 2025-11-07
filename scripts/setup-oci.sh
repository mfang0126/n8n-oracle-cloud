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

# Load config
if [ ! -f .env ]; then
    error ".env file not found. Copy .env.example to .env and fill it out."
fi

source .env

# Verify required vars
[ -z "$COMPARTMENT_OCID" ] && error "COMPARTMENT_OCID not set in .env"
[ -z "$AVAILABILITY_DOMAIN" ] && error "AVAILABILITY_DOMAIN not set in .env"
[ -z "$UBUNTU_IMAGE_OCID" ] && error "UBUNTU_IMAGE_OCID not set in .env"
[ -z "$SSH_PUBLIC_KEY_PATH" ] && error "SSH_PUBLIC_KEY_PATH not set in .env"

log "Creating OCI VM in Singapore..."

# Check if VM already exists
EXISTING_VM=$(oci compute instance list \
    --compartment-id "$COMPARTMENT_OCID" \
    --display-name "$VM_DISPLAY_NAME" \
    --lifecycle-state RUNNING \
    --query 'data[0].id' \
    --raw-output 2>/dev/null || echo "")

if [ ! -z "$EXISTING_VM" ]; then
    warn "VM '$VM_DISPLAY_NAME' already exists"
    VM_IP=$(oci compute instance list-vnics \
        --instance-id "$EXISTING_VM" \
        --query 'data[0]."public-ip"' \
        --raw-output)
    log "Existing VM IP: $VM_IP"
    echo "$VM_IP" > .vm-ip
    exit 0
fi

# Create VM
log "Launching instance (this takes 2-5 minutes)..."
INSTANCE_JSON=$(oci compute instance launch \
    --availability-domain "$AVAILABILITY_DOMAIN" \
    --compartment-id "$COMPARTMENT_OCID" \
    --shape VM.Standard.A1.Flex \
    --shape-config '{"ocpus":4,"memoryInGBs":24}' \
    --image-id "$UBUNTU_IMAGE_OCID" \
    --display-name "$VM_DISPLAY_NAME" \
    --ssh-authorized-keys-file "$SSH_PUBLIC_KEY_PATH" \
    --assign-public-ip true \
    --wait-for-state RUNNING)

VM_ID=$(echo "$INSTANCE_JSON" | jq -r '.data.id')
log "VM created: $VM_ID"

# Get public IP
log "Fetching public IP..."
VM_IP=$(oci compute instance list-vnics \
    --instance-id "$VM_ID" \
    --query 'data[0]."public-ip"' \
    --raw-output)

# Save IP
echo "$VM_IP" > .vm-ip
log "VM IP: $VM_IP (saved to .vm-ip)"

# Get security list and open ports
log "Opening firewall ports (22, 80, 443, 3000)..."
SUBNET_ID=$(oci compute instance list-vnics \
    --instance-id "$VM_ID" \
    --query 'data[0]."subnet-id"' \
    --raw-output)

SECURITY_LIST_ID=$(oci network subnet get \
    --subnet-id "$SUBNET_ID" \
    --query 'data."security-list-ids"[0]' \
    --raw-output)

# Add ingress rules (only ports needed for web - no port 5678 for n8n)
oci network security-list update \
    --security-list-id "$SECURITY_LIST_ID" \
    --ingress-security-rules '[
        {"source":"0.0.0.0/0","protocol":"6","tcpOptions":{"destinationPortRange":{"min":22,"max":22}},"description":"SSH"},
        {"source":"0.0.0.0/0","protocol":"6","tcpOptions":{"destinationPortRange":{"min":80,"max":80}},"description":"HTTP"},
        {"source":"0.0.0.0/0","protocol":"6","tcpOptions":{"destinationPortRange":{"min":443,"max":443}},"description":"HTTPS"},
        {"source":"0.0.0.0/0","protocol":"6","tcpOptions":{"destinationPortRange":{"min":3000,"max":3000}},"description":"Web App"}
    ]' \
    --force 2>/dev/null || warn "Security list rules may already exist"

log "✅ VM ready!"
log ""
log "Next steps:"
log "  1. Wait 30 seconds for VM to boot"
log "  2. Run: ./scripts/deploy.sh"
log ""
log "To SSH manually: ssh ubuntu@$VM_IP"
log ""
log "Note: Only web port (3000) is exposed. n8n runs internally for web app use."
