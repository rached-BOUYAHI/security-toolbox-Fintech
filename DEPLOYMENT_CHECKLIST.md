# 🎯 Security Toolbox - Deployment Checklist

## ✅ Pre-Deployment

- [ ] OpenStack access configured (`source ~/openrc.sh`)
- [ ] Sufficient quota (8 vCPU, 32GB RAM, 500GB disk)
- [ ] OpenTofu/Terraform installed
- [ ] OpenStack CLI installed (`python3-openstackclient`)
- [ ] SSH key pair created in OpenStack
- [ ] Downloaded and extracted `security-toolbox-complete.tar.gz`

## ✅ Phase 1: Infrastructure (15 minutes)

- [ ] Navigate to extracted directory
- [ ] Run `./deploy.sh` OR follow manual steps
- [ ] Verify instance created successfully
- [ ] Note down public IP address: _________________
- [ ] Test SSH connection: `ssh ubuntu@<PUBLIC_IP>`

## ✅ Phase 2: System Verification (5 minutes)

On the instance:

- [ ] Check cloud-init completed: `cat /opt/security-toolbox/READY`
- [ ] Verify Docker running: `sudo systemctl status docker`
- [ ] Check directory structure: `ls -la /opt/security-toolbox/`
- [ ] Verify disk space: `df -h` (should have ~480GB available)

## ✅ Phase 3: Configuration (10 minutes)

- [ ] Upload files: `docker-compose.yml`, `.env.template`, `nginx.conf`, scripts
- [ ] Copy `.env.template` to `.env`: `cp .env.template .env`
- [ ] Edit `.env` and update ALL passwords:
  - [ ] POSTGRES_PASSWORD
  - [ ] DD_DB_PASSWORD
  - [ ] SONAR_DB_PASSWORD
  - [ ] DD_SECRET_KEY (32 chars)
  - [ ] DD_CREDENTIAL_AES_256_KEY (32 chars)
  - [ ] DD_ADMIN_PASSWORD
  - [ ] DD_ADMIN_EMAIL
  - [ ] PUBLIC_URL (your public IP)
- [ ] Verify .env has no syntax errors
- [ ] Make scripts executable: `chmod +x scripts/*.sh`

## ✅ Phase 4: Deploy Services (15-20 minutes)

- [ ] Start services: `docker-compose up -d`
- [ ] Wait 5-10 minutes for all services to start
- [ ] Check status: `docker-compose ps` (all should be "Up" and "healthy")
- [ ] Check logs: `docker-compose logs -f` (look for errors)
- [ ] Verify databases initialized: `docker-compose logs postgres | grep "database system is ready"`

## ✅ Phase 5: Access & Initial Setup (10 minutes)

- [ ] Access DefectDojo: `http://<PUBLIC_IP>/defectdojo/`
  - [ ] Login with admin credentials
  - [ ] Change password (if using default)
  - [ ] Navigate to Configuration → API Key
  - [ ] Generate API token
  - [ ] Save token: _________________________________

- [ ] Access SonarQube: `http://<PUBLIC_IP>:9000/`
  - [ ] Login with admin/admin
  - [ ] Change admin password (forced)
  - [ ] Create new token (My Account → Security → Generate)
  - [ ] Save token: _________________________________

- [ ] Access Portainer: `https://<PUBLIC_IP>:9443/`
  - [ ] Login with admin credentials
  - [ ] Verify all containers visible
  - [ ] Check resource usage

## ✅ Phase 6: GitLab Integration (15 minutes)

- [ ] In DefectDojo:
  - [ ] Create Product (name: your GitLab project)
  - [ ] Note Product ID: __________
  - [ ] Create Engagement (name: "CI/CD Scans", type: CI/CD)
  - [ ] Note Engagement ID: __________

- [ ] In SonarQube:
  - [ ] Create Project
  - [ ] Get project key: _________________________________

- [ ] In GitLab Project (Settings → CI/CD → Variables):
  - [ ] Add `SECURITY_TOOLBOX_URL`: `http://<PUBLIC_IP>`
  - [ ] Add `DEFECTDOJO_TOKEN`: <from DefectDojo>
  - [ ] Add `SONARQUBE_TOKEN`: <from SonarQube>

- [ ] Copy `.gitlab-ci.yml` to your project root
- [ ] Update in `.gitlab-ci.yml`:
  - [ ] `DEFECTDOJO_PRODUCT_ID`
  - [ ] `DEFECTDOJO_ENGAGEMENT_ID`
- [ ] Commit and push: `git add .gitlab-ci.yml && git commit -m "Add security pipeline" && git push`

## ✅ Phase 7: Test & Verify (10 minutes)

- [ ] Trigger test pipeline: `git commit --allow-empty -m "Test security scan" && git push`
- [ ] Watch pipeline in GitLab (CI/CD → Pipelines)
- [ ] Verify stages complete:
  - [ ] prepare
  - [ ] sast
  - [ ] secrets
  - [ ] dependencies
  - [ ] sbom
  - [ ] iac (if applicable)
  - [ ] containers (if applicable)
  - [ ] api (if applicable)
  - [ ] aggregate
- [ ] Check DefectDojo for imported findings
- [ ] Verify findings appear in correct engagement

## ✅ Phase 8: Production Hardening (15 minutes)

- [ ] Set up automated backups: `crontab -e` and add backup job
- [ ] Test backup: `/opt/security-toolbox/scripts/backup.sh`
- [ ] Verify backup created in `/opt/security-toolbox/backups/`
- [ ] Configure log rotation (already done by cloud-init)
- [ ] Update security group to restrict SSH to your IP only
- [ ] Consider setting up SSL/TLS (Let's Encrypt)
- [ ] Configure email notifications for Watchtower updates
- [ ] Set up monitoring/alerting (optional)

## ✅ Documentation

- [ ] Document service URLs in team wiki
- [ ] Share credentials with team (use password manager!)
- [ ] Create runbook for common operations
- [ ] Schedule training session for team
- [ ] Set up regular review schedule (weekly/monthly)

## ✅ Post-Deployment Verification

Run these tests 24 hours after deployment:

- [ ] All containers still running: `docker-compose ps`
- [ ] No restart loops: `docker-compose ps` (check "Up" time)
- [ ] Disk space OK: `df -h`
- [ ] Memory OK: `free -h`
- [ ] Backup ran successfully: `ls -lh /opt/security-toolbox/backups/`
- [ ] Watchtower logs OK: `docker-compose logs watchtower`
- [ ] No errors in nginx: `docker-compose logs nginx-proxy | grep -i error`

## 🚨 Troubleshooting

If anything fails, check:

1. **Container logs:** `docker-compose logs <service-name>`
2. **System resources:** `free -h`, `df -h`
3. **Network connectivity:** `ping google.com`
4. **Firewall rules:** `sudo ufw status`
5. **Security group:** `openstack security group rule list <sg-id>`

Common issues:
- Services slow to start: Wait longer (SonarQube takes 5-10 min)
- Out of memory: Increase instance RAM
- Can't access UI: Check firewall and security group
- Database errors: Check postgres logs

## 📊 Success Metrics

After deployment, you should have:

✅ **100% container health** (all services "Up" and "healthy")  
✅ **Zero authentication errors** (can login to all services)  
✅ **GitLab pipeline success** (all stages green)  
✅ **Findings in DefectDojo** (scans imported successfully)  
✅ **Automated backups** (cron job running)  
✅ **Monitoring active** (Portainer accessible)  

## 🎉 Deployment Complete!

Once all checkboxes are ticked, your Security Toolbox is production-ready!

---

**Time Estimate:** 1.5 - 2 hours total  
**Difficulty:** Medium  
**Support:** Check DEPLOYMENT_GUIDE.md or README.md  

**Last Updated:** 2026-02-16
