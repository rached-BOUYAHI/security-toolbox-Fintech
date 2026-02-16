# Security Toolbox - Complete Deployment Guide

## Prerequisites

Before deploying, ensure you have:

- [x] OpenStack access with sufficient quota (8 vCPU, 32GB RAM, 500GB disk minimum)
- [x] SSH key pair created in OpenStack
- [x] Network configured with external access
- [x] OpenTofu/Terraform installed on your workstation
- [x] OpenStack CLI configured (`source openrc.sh`)

---

## Phase 1: Create Custom OpenStack Flavor

```bash
# Source your OpenStack credentials
source ~/openrc.sh

# Create the production flavor
openstack flavor create security.toolbox.production \
  --vcpus 8 \
  --ram 32768 \
  --disk 500 \
  --description "Security Toolbox Production (8 vCPU, 32GB RAM, 500GB disk)"

# Verify it was created
openstack flavor list | grep security.toolbox

# Optional: Create dev flavor for testing
openstack flavor create security.toolbox.dev \
  --vcpus 6 \
  --ram 16384 \
  --disk 250 \
  --description "Security Toolbox Development (6 vCPU, 16GB RAM, 250GB disk)"
```

---

## Phase 2: Configure OpenTofu Variables

### Step 1: Update main.tf variables

Edit `main.tf` and update these values:

```hcl
variable "image_name" {
  default = "Ubuntu-Noble-24.04"  # ← Get exact name from: openstack image list
}

variable "network_name" {
  default = "your-network-name"  # ← Get from: openstack network list
}

variable "key_pair_name" {
  default = "your-ssh-key"  # ← Get from: openstack keypair list
}

variable "floating_ip_pool" {
  default = "public"  # ← Get from: openstack network list --external
}

variable "allowed_ssh_cidr" {
  default = "YOUR_IP/32"  # ← IMPORTANT: Set your IP for security!
}
```

### Step 2: Get the correct values

```bash
# Get image name
openstack image list | grep -i ubuntu | grep -i noble

# Get network name
openstack network list

# Get floating IP pool
openstack network list --external

# Get your SSH key name
openstack keypair list

# Get your public IP (for SSH restriction)
curl -s https://ifconfig.me
```

---

## Phase 3: Deploy Infrastructure

### Step 1: Initialize OpenTofu

```bash
# Remove any existing OpenTofu config issues
mv ~/.tofurc ~/.tofurc.backup 2>/dev/null || true

# Initialize
tofu init
```

### Step 2: Validate configuration

```bash
tofu validate
```

### Step 3: Plan deployment

```bash
tofu plan
```

Review the plan carefully. You should see:
- 1 instance
- 1 security group with 4 rules
- 1 floating IP
- 1 floating IP association

### Step 4: Deploy

```bash
tofu apply

# Or auto-approve if you're confident
tofu apply -auto-approve
```

### Step 5: Note the outputs

Save these important outputs:
```bash
# Public IP for accessing the toolbox
tofu output public_ip

# SSH command
tofu output ssh_command
```

---

## Phase 4: Verify Instance Readiness

### Wait for cloud-init to complete (2-3 minutes)

```bash
# SSH into the instance
ssh ubuntu@<PUBLIC_IP>

# Check cloud-init status
cloud-init status --wait

# Verify readiness marker
cat /opt/security-toolbox/READY

# Check Docker is running
sudo systemctl status docker

# Verify directory structure
ls -la /opt/security-toolbox/
```

---

## Phase 5: Deploy Security Tools

### Step 1: Upload configuration files

From your local machine:

```bash
# Set variables
PUBLIC_IP=$(tofu output -raw public_ip)

# Create scripts directory locally
mkdir -p scripts

# Copy the database script
cp create-multiple-postgresql-databases.sh scripts/

# Upload all files
scp docker-compose.yml ubuntu@${PUBLIC_IP}:/opt/security-toolbox/
scp .env.template ubuntu@${PUBLIC_IP}:/opt/security-toolbox/.env
scp nginx.conf ubuntu@${PUBLIC_IP}:/opt/security-toolbox/nginx/
scp scripts/create-multiple-postgresql-databases.sh ubuntu@${PUBLIC_IP}:/opt/security-toolbox/scripts/
scp .gitlab-ci.yml ubuntu@${PUBLIC_IP}:/opt/security-toolbox/.gitlab-ci.yml.template
```

### Step 2: Configure environment variables

```bash
# SSH into the instance
ssh ubuntu@${PUBLIC_IP}

# Edit the .env file
cd /opt/security-toolbox
nano .env
```

**CRITICAL: Update these values:**
```bash
# Strong passwords
POSTGRES_PASSWORD=<generate-strong-password>
DD_DB_PASSWORD=<generate-strong-password>
SONAR_DB_PASSWORD=<generate-strong-password>

# DefectDojo secrets
DD_SECRET_KEY=<generate-random-32-chars>
DD_CREDENTIAL_AES_256_KEY=<generate-random-32-chars>
DD_ADMIN_PASSWORD=<your-admin-password>
DD_ADMIN_EMAIL=<your-email>

# Public URL
PUBLIC_URL=http://<YOUR_PUBLIC_IP>
```

Generate strong passwords:
```bash
# Generate passwords
openssl rand -base64 32  # Use for passwords
openssl rand -hex 16     # Use for secret keys
```

### Step 3: Deploy the stack

```bash
cd /opt/security-toolbox

# Start all services
docker-compose up -d

# Watch the logs
docker-compose logs -f

# Wait for all services to be healthy (5-10 minutes)
# Press Ctrl+C when you see "Listening at: http://0.0.0.0:8080" from DefectDojo
```

### Step 4: Verify deployment

```bash
# Check all containers are running
docker-compose ps

# Should show all services as "Up" and "healthy"

# Check specific services
docker-compose ps postgres
docker-compose ps defectdojo-uwsgi
docker-compose ps sonarqube
```

---

## Phase 6: Access and Configure Services

### Access URLs

```
Main Dashboard:    http://<PUBLIC_IP>/
DefectDojo:        http://<PUBLIC_IP>/defectdojo/
SonarQube:         http://<PUBLIC_IP>:9000/
OWASP ZAP:         http://<PUBLIC_IP>:8081/
Portainer:         https://<PUBLIC_IP>:9443/
Trivy Server:      http://<PUBLIC_IP>:8082/
```

### Initial Configuration

#### 1. DefectDojo

```
URL: http://<PUBLIC_IP>/defectdojo/
Username: admin (from .env DD_ADMIN_USER)
Password: <from .env DD_ADMIN_PASSWORD>
```

**Post-login steps:**
1. Go to Configuration → API Key
2. Generate API token
3. Save token for GitLab CI integration

#### 2. SonarQube

```
URL: http://<PUBLIC_IP>:9000/
Username: admin
Password: admin (you'll be forced to change)
```

**Post-login steps:**
1. Change admin password
2. Go to Administration → Security → Users
3. Generate token for GitLab CI
4. Create new project for your GitLab repo

#### 3. Portainer

```
URL: https://<PUBLIC_IP>:9443/
Username: admin
Password: admin (from PORTAINER_PASSWORD in .env)
```

---

## Phase 7: GitLab Integration

### Step 1: Add CI/CD Variables in GitLab

In your GitLab project:

1. Go to Settings → CI/CD → Variables
2. Add these variables:

```
SECURITY_TOOLBOX_URL:  http://<PUBLIC_IP>
DEFECTDOJO_TOKEN:      <token-from-defectdojo>
SONARQUBE_TOKEN:       <token-from-sonarqube>
```

### Step 2: Add .gitlab-ci.yml to your project

```bash
# Copy the template
cp /opt/security-toolbox/.gitlab-ci.yml.template .gitlab-ci.yml

# Edit and customize
nano .gitlab-ci.yml

# Update these:
DEFECTDOJO_PRODUCT_ID: "1"       # Create product in DefectDojo first
DEFECTDOJO_ENGAGEMENT_ID: "1"    # Create engagement in DefectDojo first

# Commit and push
git add .gitlab-ci.yml
git commit -m "Add security scanning pipeline"
git push
```

### Step 3: Create DefectDojo Product and Engagement

In DefectDojo web interface:

1. **Create Product:**
   - Products → Add Product
   - Name: Your GitLab project name
   - Product Type: Web Application / API / etc.
   - Note the Product ID

2. **Create Engagement:**
   - Select your product
   - Engagements → Add Engagement
   - Name: "CI/CD Automated Scans"
   - Type: CI/CD
   - Note the Engagement ID

3. **Update .gitlab-ci.yml:**
   Replace `DEFECTDOJO_PRODUCT_ID` and `DEFECTDOJO_ENGAGEMENT_ID`

---

## Phase 8: Test the Pipeline

### Trigger a test scan

```bash
# In your GitLab project
git commit --allow-empty -m "Trigger security scan"
git push
```

Watch the pipeline:
1. Go to CI/CD → Pipelines
2. Click on the latest pipeline
3. Watch each stage complete
4. Check DefectDojo for imported findings

---

## Phase 9: Maintenance and Monitoring

### Daily Health Checks

```bash
# SSH into instance
ssh ubuntu@<PUBLIC_IP>

# Check all services
cd /opt/security-toolbox
docker-compose ps

# Check logs
docker-compose logs --tail=100

# Check disk usage
df -h

# Check memory
free -h
```

### Backup

```bash
# Create backup script
cat > /opt/security-toolbox/scripts/backup.sh <<'EOF'
#!/bin/bash
BACKUP_DIR=/opt/security-toolbox/backups
DATE=$(date +%Y%m%d_%H%M%S)

mkdir -p $BACKUP_DIR

# Backup databases
docker-compose exec -T postgres pg_dumpall -U postgres > $BACKUP_DIR/postgres_$DATE.sql

# Backup volumes
tar -czf $BACKUP_DIR/volumes_$DATE.tar.gz /opt/security-toolbox/data/

# Keep only last 7 days
find $BACKUP_DIR -name "*.sql" -mtime +7 -delete
find $BACKUP_DIR -name "*.tar.gz" -mtime +7 -delete

echo "Backup completed: $DATE"
EOF

chmod +x /opt/security-toolbox/scripts/backup.sh

# Set up cron job
(crontab -l 2>/dev/null; echo "0 2 * * * /opt/security-toolbox/scripts/backup.sh") | crontab -
```

### Updates

```bash
# Watchtower will auto-update containers
# But for manual updates:

cd /opt/security-toolbox
docker-compose pull
docker-compose up -d
```

---

## Troubleshooting

### Issue: Services won't start

```bash
# Check logs
docker-compose logs <service-name>

# Common issues:
# 1. Not enough memory - check: free -h
# 2. Port conflicts - check: netstat -tulpn
# 3. Database not ready - wait longer, check postgres logs
```

### Issue: Can't access services

```bash
# Check firewall
sudo ufw status

# Check nginx
docker-compose logs nginx-proxy

# Check security group
openstack security group rule list <security-group-id>
```

### Issue: Out of disk space

```bash
# Clean up Docker
docker system prune -a --volumes

# Check largest directories
du -sh /opt/security-toolbox/*
```

---

## Scaling Considerations

### If you need more resources:

1. **Vertical Scaling:**
   ```bash
   # Create larger flavor
   openstack flavor create security.toolbox.xlarge \
     --vcpus 16 \
     --ram 65536 \
     --disk 1000
   
   # Update instance (requires rebuild)
   openstack server resize <instance-id> --flavor security.toolbox.xlarge
   openstack server resize confirm <instance-id>
   ```

2. **Horizontal Scaling:**
   - Separate DefectDojo and SonarQube to different instances
   - Use external PostgreSQL cluster
   - Add load balancer

---

## Success Metrics

After deployment, you should have:

- ✅ All containers running and healthy
- ✅ DefectDojo accessible and configured
- ✅ SonarQube accessible and configured
- ✅ GitLab pipeline running successfully
- ✅ Findings appearing in DefectDojo
- ✅ Automated backups running
- ✅ Monitoring in place

---

## Support and Resources

### Documentation

- DefectDojo: https://documentation.defectdojo.com/
- SonarQube: https://docs.sonarqube.org/
- Trivy: https://aquasecurity.github.io/trivy/
- Semgrep: https://semgrep.dev/docs/

### Getting Help

1. Check container logs: `docker-compose logs <service>`
2. Check application logs in DefectDojo/SonarQube UIs
3. Review OpenStack instance console: `openstack console log show <instance-id>`

---

**Deployment Complete!** 🎉

Your Security Toolbox is now ready for production use.
