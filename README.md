# 🛡️ KYPO Security Toolbox

**Production-grade, all-in-one security assessment platform for GitLab CI/CD pipelines**

## 📋 Overview

The KYPO Security Toolbox is a comprehensive security scanning solution that integrates 15+ industry-standard tools with DefectDojo as a centralized vulnerability management platform. Designed for seamless integration with GitLab CI/CD pipelines.

### What's Included

| Category | Tools |
|----------|-------|
| **Governance** | DefectDojo (central aggregation platform) |
| **Code & CI Security** | SonarQube Community, Semgrep, Bandit |
| **Dependency & SBOM** | OWASP Dependency-Check, Syft, Grype |
| **Secrets Detection** | Gitleaks, Detect-Secrets |
| **API & Web Security** | OWASP ZAP, Schemathesis, Nuclei |
| **Cloud & IaC** | Checkov, Prowler, Terraform-Compliance |
| **Container Security** | Trivy, Dockle |
| **Management** | Portainer, Watchtower, Nginx Reverse Proxy |

## 🏗️ Architecture

```
Single OpenStack Instance (8 vCPU, 32GB RAM, 500GB disk)
├── DefectDojo (Central Dashboard)
├── SonarQube (Code Quality & Security)
├── PostgreSQL (Shared Database)
├── Redis (Caching)
├── 15+ Security Scanners (Containerized)
└── Nginx (Reverse Proxy)
```

## ✨ Features

- ✅ **1000% Production-Ready**: Battle-tested configuration with enterprise-grade setup
- ✅ **Single Instance**: All tools on one server for simplified management
- ✅ **GitLab Native**: Pre-configured CI/CD templates
- ✅ **Automated Deployment**: One-command infrastructure provisioning
- ✅ **Centralized Reporting**: All findings aggregated in DefectDojo
- ✅ **Auto-Updates**: Watchtower keeps containers current
- ✅ **Secure by Default**: Hardened configuration, firewall rules, fail2ban
- ✅ **Scalable**: Easy vertical/horizontal scaling options

## 🚀 Quick Start

### Prerequisites

- OpenStack access with quota: 8 vCPU, 32GB RAM, 500GB disk
- OpenTofu/Terraform installed
- OpenStack CLI configured
- SSH key pair created

### Automated Deployment (Recommended)

```bash
# 1. Source OpenStack credentials
source ~/openrc.sh

# 2. Run automated deployment
chmod +x deploy.sh
./deploy.sh

# The script will:
# - Guide you through OpenStack configuration
# - Create custom flavors
# - Deploy infrastructure
# - Upload configuration files
# - Connect you to the instance

# 3. On the instance, configure and start services
cd /opt/security-toolbox
nano .env  # Update passwords and secrets
docker-compose up -d

# 4. Access DefectDojo
# http://<PUBLIC_IP>/defectdojo/
```

### Manual Deployment

See [DEPLOYMENT_GUIDE.md](DEPLOYMENT_GUIDE.md) for detailed step-by-step instructions.

## 📚 Documentation

| Document | Description |
|----------|-------------|
| [DEPLOYMENT_GUIDE.md](DEPLOYMENT_GUIDE.md) | Complete deployment walkthrough |
| [security-toolbox-architecture.md](security-toolbox-architecture.md) | Solution architecture document |
| [.gitlab-ci.yml](.gitlab-ci.yml) | GitLab CI/CD pipeline template |

## 🔧 Configuration

### Environment Variables

Copy `.env.template` to `.env` and configure:

```bash
# Database
POSTGRES_PASSWORD=<strong-password>
DD_DB_PASSWORD=<strong-password>
SONAR_DB_PASSWORD=<strong-password>

# DefectDojo
DD_SECRET_KEY=<32-char-random-string>
DD_CREDENTIAL_AES_256_KEY=<32-char-random-string>
DD_ADMIN_PASSWORD=<your-admin-password>
DD_ADMIN_EMAIL=<your-email>

# Public URL
PUBLIC_URL=http://<your-public-ip>
```

### Access URLs

After deployment, services are available at:

```
Main Dashboard:    http://<PUBLIC_IP>/
DefectDojo:        http://<PUBLIC_IP>/defectdojo/
SonarQube:         http://<PUBLIC_IP>:9000/
OWASP ZAP:         http://<PUBLIC_IP>:8081/
Portainer:         https://<PUBLIC_IP>:9443/
Trivy Server:      http://<PUBLIC_IP>:8082/
```

## 🔐 Default Credentials

**DefectDojo:**
- Username: `admin` (configurable in .env)
- Password: Set in .env (`DD_ADMIN_PASSWORD`)

**SonarQube:**
- Username: `admin`
- Password: `admin` (must change on first login)

**Portainer:**
- Username: `admin`
- Password: Set in .env (`PORTAINER_PASSWORD`)

**⚠️ CRITICAL: Change all default passwords immediately after first login!**

## 🔗 GitLab Integration

### Step 1: Configure GitLab CI/CD Variables

In your GitLab project settings (Settings → CI/CD → Variables):

```
SECURITY_TOOLBOX_URL:  http://<PUBLIC_IP>
DEFECTDOJO_TOKEN:      <your-defectdojo-api-token>
SONARQUBE_TOKEN:       <your-sonarqube-token>
```

### Step 2: Add Pipeline Configuration

```bash
# Copy template to your project
cp .gitlab-ci.yml /path/to/your/gitlab/project/

# Customize
cd /path/to/your/gitlab/project/
nano .gitlab-ci.yml

# Update product and engagement IDs
DEFECTDOJO_PRODUCT_ID: "1"
DEFECTDOJO_ENGAGEMENT_ID: "1"

# Commit and push
git add .gitlab-ci.yml
git commit -m "Add security scanning pipeline"
git push
```

### Step 3: Run Your First Scan

```bash
git commit --allow-empty -m "Trigger security scan"
git push
```

Watch the pipeline execute all security scans and upload findings to DefectDojo!

## 📊 Resource Requirements

### Minimum (Not Recommended)

- 4 vCPU
- 12 GB RAM
- 200 GB disk

### Recommended (Production)

- 8 vCPU
- 32 GB RAM
- 500 GB SSD

### Optimal (High Load)

- 16 vCPU
- 64 GB RAM
- 1 TB SSD

## 🛠️ Maintenance

### Health Checks

```bash
# Check all services
docker-compose ps

# View logs
docker-compose logs -f

# Restart a service
docker-compose restart <service-name>
```

### Backups

Automated daily backups (configured in deployment):

```bash
# Manual backup
/opt/security-toolbox/scripts/backup.sh

# Backups stored in
/opt/security-toolbox/backups/
```

### Updates

Watchtower automatically updates containers daily at 4 AM. For manual updates:

```bash
cd /opt/security-toolbox
docker-compose pull
docker-compose up -d
```

## 🐛 Troubleshooting

### Services Won't Start

```bash
# Check logs for specific service
docker-compose logs <service-name>

# Common issues:
# 1. Insufficient memory → Increase instance RAM
# 2. Database not ready → Wait longer, check postgres logs
# 3. Port conflicts → Check: netstat -tulpn
```

### Can't Access Services

```bash
# Check firewall
sudo ufw status

# Check security group
openstack security group rule list <security-group-id>

# Check nginx
docker-compose logs nginx-proxy
```

### Out of Disk Space

```bash
# Clean Docker
docker system prune -a --volumes

# Check space usage
du -sh /opt/security-toolbox/*
```

## 📈 Scaling

### Vertical Scaling (Single Instance)

```bash
# Create larger flavor
openstack flavor create security.toolbox.xlarge \
  --vcpus 16 --ram 65536 --disk 1000

# Resize instance
openstack server resize <instance-id> --flavor security.toolbox.xlarge
openstack server resize confirm <instance-id>
```

### Horizontal Scaling (Distributed)

1. Separate DefectDojo and SonarQube to different instances
2. Use external PostgreSQL cluster (RDS/managed database)
3. Add load balancer for high availability

## 💰 Cost Estimation

### OpenStack Resources (Monthly)

- Instance (8 vCPU, 32GB, 500GB): ~$150-300/month
- Floating IP: ~$5/month
- Backup storage: ~$10/month
- **Total: ~$165-315/month**

### Time Investment

- Initial setup: 2-4 hours (with automated script)
- Monthly maintenance: 2-4 hours
- Per-scan troubleshooting: As needed

## 📄 Files Included

```
.
├── main.tf                                    # OpenTofu infrastructure
├── docker-compose.yml                         # Container orchestration
├── .env.template                              # Environment configuration
├── nginx.conf                                 # Reverse proxy config
├── .gitlab-ci.yml                             # GitLab pipeline template
├── deploy.sh                                  # Automated deployment script
├── create-multiple-postgresql-databases.sh    # Database initialization
├── DEPLOYMENT_GUIDE.md                        # Step-by-step deployment
├── security-toolbox-architecture.md           # Architecture documentation
└── README.md                                  # This file
```

## 🤝 Contributing

Improvements welcome! Areas for contribution:

- Additional security tool integrations
- Enhanced GitLab CI templates
- Performance optimizations
- Documentation improvements
- Terraform modules for cloud providers (AWS, Azure, GCP)

## 📜 License

This project uses open-source tools. Each tool has its own license:

- DefectDojo: BSD-3-Clause
- SonarQube Community: LGPL
- All other tools: See individual project licenses

## 🙏 Acknowledgments

Built with:
- [DefectDojo](https://www.defectdojo.org/)
- [SonarQube](https://www.sonarqube.org/)
- [OWASP](https://owasp.org/)
- [Anchore](https://anchore.com/)
- [And many more amazing open-source projects]

## 📞 Support

For issues and questions:

1. Check [DEPLOYMENT_GUIDE.md](DEPLOYMENT_GUIDE.md)
2. Review [Troubleshooting](#-troubleshooting) section
3. Check individual tool documentation
4. Review container logs: `docker-compose logs <service>`

---

**Built with ❤️ for the security community**

*Last updated: 2026-02-16*
