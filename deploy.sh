#!/bin/bash
# ============================================
# Security Toolbox - Automated Deployment
# ============================================
# This script automates the deployment process
# ============================================

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Functions
print_success() {
    echo -e "${GREEN}✓ $1${NC}"
}

print_error() {
    echo -e "${RED}✗ $1${NC}"
}

print_warning() {
    echo -e "${YELLOW}⚠ $1${NC}"
}

print_info() {
    echo -e "${NC}→ $1${NC}"
}

# Banner
echo "=========================================="
echo "Security Toolbox - Automated Deployment"
echo "=========================================="
echo ""

# Step 1: Check Prerequisites
print_info "Checking prerequisites..."

if ! command -v tofu &> /dev/null; then
    print_error "OpenTofu not found. Please install it first."
    exit 1
fi
print_success "OpenTofu found"

if ! command -v openstack &> /dev/null; then
    print_error "OpenStack CLI not found. Please install python3-openstackclient"
    exit 1
fi
print_success "OpenStack CLI found"

if ! openstack token issue &>/dev/null; then
    print_error "Not authenticated to OpenStack. Please run: source ~/openrc.sh"
    exit 1
fi
print_success "OpenStack authentication OK"

echo ""

# Step 2: Gather Information
print_info "Gathering OpenStack information..."

echo ""
echo "Available images:"
openstack image list --format table | grep -i ubuntu | nl
echo ""
read -p "Select image number (or press Enter for auto-detect Ubuntu Noble): " IMAGE_NUM

if [ -z "$IMAGE_NUM" ]; then
    IMAGE_NAME=$(openstack image list -f value -c Name | grep -i ubuntu | grep -i noble | head -1)
else
    IMAGE_NAME=$(openstack image list -f value -c Name | grep -i ubuntu | sed -n "${IMAGE_NUM}p")
fi

print_success "Using image: $IMAGE_NAME"

echo ""
echo "Available networks:"
openstack network list --format table | nl
echo ""
read -p "Select network number: " NET_NUM
NETWORK_NAME=$(openstack network list -f value -c Name | sed -n "${NET_NUM}p")
print_success "Using network: $NETWORK_NAME"

echo ""
echo "Available SSH key pairs:"
openstack keypair list --format table | nl
echo ""
read -p "Select keypair number: " KEY_NUM
KEY_PAIR=$(openstack keypair list -f value -c Name | sed -n "${KEY_NUM}p")
print_success "Using keypair: $KEY_PAIR"

echo ""
echo "External networks (for floating IP):"
openstack network list --external --format table | nl
echo ""
read -p "Select external network number: " EXT_NUM
FLOAT_POOL=$(openstack network list --external -f value -c Name | sed -n "${EXT_NUM}p")
print_success "Using floating IP pool: $FLOAT_POOL"

echo ""
read -p "Enter your IP address for SSH restriction (or 0.0.0.0/0 for any): " SSH_IP
if [ -z "$SSH_IP" ]; then
    SSH_IP="0.0.0.0/0"
fi
print_success "SSH access from: $SSH_IP"

# Step 3: Create Flavor
echo ""
print_info "Creating custom OpenStack flavor..."

if openstack flavor show security.toolbox.production &>/dev/null; then
    print_warning "Flavor already exists, skipping..."
else
    openstack flavor create security.toolbox.production \
      --vcpus 8 \
      --ram 32768 \
      --disk 500 \
      --description "Security Toolbox Production" >/dev/null
    print_success "Flavor created"
fi

# Step 4: Update variables.tf
echo ""
print_info "Creating variables.auto.tfvars..."

cat > variables.auto.tfvars <<EOF
image_name          = "$IMAGE_NAME"
network_name        = "$NETWORK_NAME"
key_pair_name       = "$KEY_PAIR"
floating_ip_pool    = "$FLOAT_POOL"
allowed_ssh_cidr    = "$SSH_IP"
EOF

print_success "Variables configured"

# Step 5: Initialize OpenTofu
echo ""
print_info "Initializing OpenTofu..."

# Clean any existing config issues
mv ~/.tofurc ~/.tofurc.backup 2>/dev/null || true

tofu init
print_success "OpenTofu initialized"

# Step 6: Validate
echo ""
print_info "Validating configuration..."
tofu validate
print_success "Configuration valid"

# Step 7: Plan
echo ""
print_info "Creating deployment plan..."
tofu plan -out=tfplan
print_success "Plan created"

# Step 8: Ask for confirmation
echo ""
echo "=========================================="
echo "Ready to deploy with these settings:"
echo "=========================================="
echo "Image:            $IMAGE_NAME"
echo "Network:          $NETWORK_NAME"
echo "SSH Key:          $KEY_PAIR"
echo "Floating IP Pool: $FLOAT_POOL"
echo "SSH Access:       $SSH_IP"
echo "Flavor:           security.toolbox.production (8 vCPU, 32GB RAM, 500GB disk)"
echo "=========================================="
echo ""
read -p "Proceed with deployment? (yes/no): " CONFIRM

if [ "$CONFIRM" != "yes" ]; then
    print_warning "Deployment cancelled"
    exit 0
fi

# Step 9: Deploy
echo ""
print_info "Deploying infrastructure..."
tofu apply tfplan
print_success "Infrastructure deployed!"

# Step 10: Get outputs
echo ""
PUBLIC_IP=$(tofu output -raw public_ip)
SSH_CMD=$(tofu output -raw ssh_command)

echo ""
echo "=========================================="
echo "Deployment Successful!"
echo "=========================================="
echo ""
print_success "Public IP: $PUBLIC_IP"
print_success "SSH Command: $SSH_CMD"
echo ""
echo "Next Steps:"
echo "1. Wait 2-3 minutes for cloud-init to complete"
echo "2. SSH into instance: $SSH_CMD"
echo "3. Upload docker-compose.yml and configuration files"
echo "4. Follow DEPLOYMENT_GUIDE.md for tool deployment"
echo ""
echo "=========================================="

# Step 11: Offer to copy files
echo ""
read -p "Do you want to upload configuration files now? (yes/no): " UPLOAD

if [ "$UPLOAD" = "yes" ]; then
    print_info "Waiting 60 seconds for instance to be ready..."
    sleep 60
    
    print_info "Uploading files to $PUBLIC_IP..."
    
    # Create scripts directory
    mkdir -p scripts
    cp create-multiple-postgresql-databases.sh scripts/ 2>/dev/null || true
    
    scp -o StrictHostKeyChecking=no docker-compose.yml ubuntu@${PUBLIC_IP}:/opt/security-toolbox/ || print_error "Failed to upload docker-compose.yml"
    scp -o StrictHostKeyChecking=no .env.template ubuntu@${PUBLIC_IP}:/opt/security-toolbox/.env || print_error "Failed to upload .env"
    scp -o StrictHostKeyChecking=no nginx.conf ubuntu@${PUBLIC_IP}:/opt/security-toolbox/nginx/ || print_error "Failed to upload nginx.conf"
    scp -o StrictHostKeyChecking=no scripts/create-multiple-postgresql-databases.sh ubuntu@${PUBLIC_IP}:/opt/security-toolbox/scripts/ || print_error "Failed to upload database script"
    
    print_success "Files uploaded!"
    
    echo ""
    print_info "Connecting to instance to complete setup..."
    print_warning "IMPORTANT: Edit /opt/security-toolbox/.env and update passwords!"
    echo ""
    
    ssh -o StrictHostKeyChecking=no ubuntu@${PUBLIC_IP}
fi

echo ""
print_success "All done! Check DEPLOYMENT_GUIDE.md for next steps."
