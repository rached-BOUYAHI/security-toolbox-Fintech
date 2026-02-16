# Security Toolbox - Quick Reference Card

## 🚀 Quick Deployment (5 Minutes)

```bash
# 1. Authenticate
source ~/openrc.sh

# 2. Deploy
chmod +x deploy.sh && ./deploy.sh

# 3. Configure (on instance)
cd /opt/security-toolbox
nano .env  # Update passwords
docker-compose up -d

# 4. Access
# http://<PUBLIC_IP>/defectdojo/
```

---

## 🔗 Service Access URLs

```
Main:       http://<IP>/
DefectDojo: http://<IP>/defectdojo/
SonarQube:  http://<IP>:9000/
ZAP:        http://<IP>:8081/
Portainer:  https://<IP>:9443/
Trivy:      http://<IP>:8082/
```

---

## 🔑 Default Credentials

| Service | Username | Password |
|---------|----------|----------|
| DefectDojo | admin | Set in .env |
| SonarQube | admin | admin (change!) |
| Portainer | admin | Set in .env |

---

## 📊 Required Resources

**Minimum:** 8 vCPU, 32GB RAM, 500GB disk

---

## 🛠️ Common Commands

### Check Status
```bash
docker-compose ps
docker-compose logs -f
```

### Restart Service
```bash
docker-compose restart <service>
```

### Update All
```bash
docker-compose pull
docker-compose up -d
```

### Backup
```bash
/opt/security-toolbox/scripts/backup.sh
```

### Clean Disk
```bash
docker system prune -a --volumes
```

---

## 🔧 GitLab Integration

### Add Variables (Settings → CI/CD → Variables)
```
SECURITY_TOOLBOX_URL:  http://<IP>
DEFECTDOJO_TOKEN:      <from-defectdojo>
SONARQUBE_TOKEN:       <from-sonarqube>
```

### Copy Pipeline
```bash
cp .gitlab-ci.yml /your/project/
git add .gitlab-ci.yml
git commit -m "Add security pipeline"
git push
```

---

## 🐛 Troubleshooting Quick Fixes

### Services Won't Start
```bash
# Check memory
free -h

# Check logs
docker-compose logs postgres
docker-compose logs defectdojo-uwsgi
```

### Can't Access Web UI
```bash
# Check firewall
sudo ufw status

# Check nginx
docker-compose logs nginx-proxy
```

### Out of Space
```bash
# Clean Docker
docker system prune -a --volumes

# Check usage
df -h
du -sh /opt/security-toolbox/*
```

---

## 📞 Get Help

1. Check logs: `docker-compose logs <service>`
2. Read DEPLOYMENT_GUIDE.md
3. Check tool documentation
4. Review instance console: `openstack console log show <id>`

---

## 🎯 Success Checklist

- [ ] Instance deployed
- [ ] All containers running: `docker-compose ps`
- [ ] DefectDojo accessible
- [ ] SonarQube accessible
- [ ] GitLab variables configured
- [ ] Test pipeline runs successfully
- [ ] Findings appear in DefectDojo
- [ ] Backups scheduled

---

**Quick tip:** Bookmark this page for instant reference!
