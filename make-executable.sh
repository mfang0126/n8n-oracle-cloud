#!/bin/bash
# Run this once to make scripts executable

chmod +x scripts/setup-oci.sh
chmod +x scripts/deploy.sh
chmod +x scripts/setup-ssl.sh
chmod +x scripts/validate.sh

echo "✅ Scripts are now executable"
echo ""
echo "Available scripts:"
echo "  ./scripts/setup-oci.sh   - Create OCI VM"
echo "  ./scripts/deploy.sh      - Deploy app (includes validation)"
echo "  ./scripts/setup-ssl.sh   - Setup HTTPS"
echo "  ./scripts/validate.sh    - Run validation tests"
