# Security Toolbox Solution Architecture
## KYPO Sandbox Security Assessment Platform

---

## Executive Summary

**Objective:** Deploy a single, comprehensive security toolbox instance integrating 15+ security scanning tools with DefectDojo as the central aggregation and governance platform.

**Deployment Model:** Single OpenStack instance with Docker Compose orchestration

**Target Environment:** KYPO Sandbox / OpenStack

**Integration:** GitLab CI/CD pipeline compatible

**Uptime Target:** 99.9% (production-grade)

---

## 1. Architecture Overview

```
┌─────────────────────────────────────────────────────────────────┐
│                    Security Toolbox Instance                     │
│                     (Ubuntu 24.04 LTS)                           │
├─────────────────────────────────────────────────────────────────┤
│                                                                   │
│  ┌──────────────────────────────────────────────────────────┐   │
│  │              Docker Compose Stack                         │   │
│  ├──────────────────────────────────────────────────────────┤   │
│  │                                                            │   │
│  │  GOVERNANCE & ORCHESTRATION                               │   │
│  │  ├─ DefectDojo (PostgreSQL backend)                       │   │
│  │  ├─ Nginx Reverse Proxy                                   │   │
│  │  └─ Redis Cache                                           │   │
│  │                                                            │   │
│  │  CODE & CI SECURITY                                       │   │
│  │  ├─ SonarQube Community (PostgreSQL backend)              │   │
│  │  ├─ Semgrep OSS                                           │   │
│  │  └─ Bandit                                                │   │
│  │                                                            │   │
│  │  DEPENDENCY & SBOM                                        │   │
│  │  ├─ OWASP Dependency-Check                                │   │
│  │  ├─ Syft                                                  │   │
│  │  └─ Grype                                                 │   │
│  │                                                            │   │
│  │  SECRETS DETECTION                                        │   │
│  │  ├─ Gitleaks                                              │   │
│  │  └─ Detect-Secrets                                        │   │
│  │                                                            │   │
│  │  API & WEB SECURITY                                       │   │
│  │  ├─ OWASP ZAP                                             │   │
│  │  ├─ Schemathesis                                          │   │
│  │  └─ Nuclei                                                │   │
│  │                                                            │   │
│  │  CLOUD & IAC SECURITY                                     │   │
│  │  ├─ Checkov                                               │   │
│  │  ├─ Prowler                                               │   │
│  │  └─ Terraform-Compliance                                  │   │
│  │                                                            │   │
│  │  CONTAINER SECURITY                                       │   │
│  │  ├─ Trivy                                                 │   │
│  │  └─ Dockle                                                │   │
│  │                                                            │   │
│  │  SHARED SERVICES                                          │   │
│  │  ├─ GitLab Runner (for CI/CD integration)                │   │
│  │  ├─ Watchtower (auto-updates)                            │   │
│  │  └─ Portainer (container management)                     │   │
│  │                                                            │   │
│  └──────────────────────────────────────────────────────────┘   │
│                                                                   │
│  PERSISTENT STORAGE                                              │
│  ├─ /opt/security-toolbox/data (Docker volumes)                 │
│  ├─ /opt/security-toolbox/config (Configurations)               │
│  └─ /opt/security-toolbox/reports (Scan results)                │
│                                                                   │
└─────────────────────────────────────────────────────────────────┘
```

---

## 2. Resource Requirements

### Recommended Instance Specifications

**Option A: Production Grade (Recommended)**
- **Flavor:** `security.toolbox.production`
- **vCPUs:** 8
- **RAM:** 32 GB
- **Disk:** 500 GB SSD
- **Network:** 1 Gbps

**Option B: Development/Testing**
- **Flavor:** `security.toolbox.dev`
- **vCPUs:** 6
- **RAM:** 16 GB
- **Disk:** 250 GB
- **Network:** 1 Gbps

**Option C: Minimal (Not Recommended)**
- **Flavor:** `security.toolbox.minimal`
- **vCPUs:** 4
- **RAM:** 12 GB
- **Disk:** 200 GB
- **Network:** 500 Mbps

### Justification

| Component | CPU | RAM | Disk | Reason |
|-----------|-----|-----|------|--------|
| DefectDojo | 1 | 4 GB | 50 GB | PostgreSQL + Django app |
| SonarQube | 2 | 8 GB | 50 GB | Requires 6GB heap, heavy indexing |
| PostgreSQL (shared) | 1 | 4 GB | 100 GB | Databases for DefectDojo + SonarQube |
| OWASP ZAP | 1 | 2 GB | 10 GB | Proxy + scanner |
| Trivy/Grype | 1 | 2 GB | 20 GB | Image scanning + CVE DB |
| All other tools | 2 | 8 GB | 50 GB | Lightweight scanners |
| OS + Docker | 0 | 4 GB | 100 GB | Ubuntu + Docker overhead |
| **TOTAL** | **8** | **32 GB** | **380 GB** | **Production minimum** |

---

## 3. Tool Selection & Rationale

### Why These Specific Tools?

| Tool | Why This One? | Alternative Rejected |
|------|--------------|---------------------|
| **SonarQube Community** | Industry standard, GitLab integration, free tier sufficient | SonarCloud (paid), CodeClimate |
| **Semgrep OSS** | Fast, accurate, 2000+ rules, GitLab CI native | CodeQL (resource heavy) |
| **Bandit** | Python-focused, lightweight, JSON output | Pylint (not security-focused) |
| **Dependency-Check** | OWASP standard, supports 20+ languages | Snyk (freemium limits) |
| **Syft** | Fast SBOM generation, CycloneDX/SPDX | Tern (slower) |
| **Grype** | Accurate CVE matching, pairs with Syft | Anchore Engine (complex) |
| **Gitleaks** | Fastest secret scanner, regex + entropy | TruffleHog (slower) |
| **Detect-Secrets** | Pre-commit hooks, baseline support | git-secrets (limited) |
| **OWASP ZAP** | Full-featured, scriptable, active + passive | Burp Suite (paid) |
| **Schemathesis** | API fuzzing from OpenAPI specs | Dredd (less features) |
| **Nuclei** | 5000+ templates, fast | Nikto (outdated) |
| **Checkov** | 1000+ policies, multi-cloud | tfsec (Terraform only) |
| **Prowler** | AWS focused, CIS benchmarks | ScoutSuite (less maintained) |
| **Terraform-Compliance** | BDD-style policies | Sentinel (Terraform Cloud) |
| **Trivy** | All-in-one, fast, accurate | Clair (complex setup) |
| **Dockle** | Dockerfile linting | Hadolint (limited scope) |
| **DefectDojo** | Central hub, deduplication, trending | Dependency-Track (SBOM only) |

---

## 4. Deployment Strategy

### Phase 1: Infrastructure Provisioning (OpenTofu)
1. Create custom OpenStack flavor
2. Provision instance with cloud-init
3. Configure security groups
4. Set up floating IP
5. Configure DNS (optional)

### Phase 2: Base System Setup (Ansible/Cloud-Init)
1. Update system packages
2. Install Docker & Docker Compose
3. Configure system limits (for SonarQube)
4. Set up log rotation
5. Install monitoring agents

### Phase 3: Tool Deployment (Docker Compose)
1. Deploy DefectDojo + PostgreSQL
2. Deploy SonarQube + PostgreSQL
3. Deploy tool containers
4. Configure nginx reverse proxy
5. Set up SSL certificates (Let's Encrypt)

### Phase 4: Integration & Testing
1. Configure DefectDojo API keys
2. Set up GitLab CI/CD integration
3. Run smoke tests
4. Configure backup schedule

---

## 5. High Availability & Disaster Recovery

### Backup Strategy
- **Database backups:** Daily automated backups to object storage
- **Configuration backups:** Git repository for IaC
- **Volume snapshots:** Weekly OpenStack snapshots
- **Retention:** 30 days

### Monitoring
- **Health checks:** Docker health checks for all containers
- **Metrics:** Prometheus + Grafana (optional)
- **Alerts:** Email notifications on failures
- **Logs:** Centralized logging to syslog

### Update Strategy
- **Watchtower:** Auto-update containers (with safeguards)
- **Manual:** SonarQube, DefectDojo (database migrations)
- **Testing:** Blue-green deployment for major updates

---

## 6. Security Hardening

### Network Security
- Security group: Allow only 22 (SSH), 80 (HTTP), 443 (HTTPS)
- Fail2ban for SSH protection
- VPN access (optional)
- No direct database ports exposed

### Container Security
- Run containers as non-root
- Read-only root filesystems where possible
- Resource limits (CPU/memory)
- Network segmentation (Docker networks)

### Secrets Management
- Environment variables in .env files (git-ignored)
- HashiCorp Vault integration (optional)
- Encrypted volumes for sensitive data

---

## 7. GitLab CI/CD Integration

All tools will have GitLab CI job templates:

```yaml
# Example .gitlab-ci.yml
stages:
  - sast
  - dependency
  - secrets
  - container
  - api
  - iac
  - aggregate

sast:semgrep:
  stage: sast
  script:
    - docker run --rm -v $(pwd):/src returntocorp/semgrep scan --json > semgrep.json
    - curl -X POST http://security-toolbox/api/v2/import-scan/ -F "file=@semgrep.json"

# Similar jobs for each tool...
```

---

## 8. Cost Estimation

### OpenStack Resources (Monthly)
- Instance (8 vCPU, 32GB, 500GB): ~$150-300/month
- Floating IP: ~$5/month
- Backup storage: ~$10/month
- **Total: ~$165-315/month**

### Maintenance Effort
- Initial setup: 8-16 hours
- Monthly maintenance: 2-4 hours
- On-demand support: As needed

---

## 9. Success Metrics

### Technical KPIs
- **Uptime:** >99.9%
- **Scan completion time:** <5 minutes per project
- **False positive rate:** <5%
- **Integration success:** 100% GitLab pipeline success

### Business KPIs
- **Vulnerabilities detected:** Tracked in DefectDojo
- **Time to remediation:** Measured per severity
- **Coverage:** % of projects scanned
- **Compliance:** Audit trail in DefectDojo

---

## 10. Implementation Risks & Mitigations

| Risk | Impact | Probability | Mitigation |
|------|--------|------------|------------|
| Resource exhaustion | High | Medium | Monitoring + auto-scaling |
| Tool incompatibility | Medium | Low | Version pinning + testing |
| Database corruption | High | Low | Daily backups + replicas |
| Network failures | Medium | Low | Health checks + alerting |
| License changes | Low | Low | OSS alternatives ready |

---

## 11. Next Steps

1. **Review & Approve** this architecture
2. **Provision** OpenStack flavor
3. **Deploy** infrastructure with OpenTofu
4. **Configure** tools with provided scripts
5. **Test** with sample GitLab project
6. **Document** runbooks
7. **Train** team on usage
8. **Go live** with monitoring

---

## Appendix A: Tool Versions (Recommended)

| Tool | Version | Docker Image |
|------|---------|--------------|
| DefectDojo | 2.33.5 | defectdojo/defectdojo-django:2.33.5 |
| SonarQube | 10.4-community | sonarqube:10.4-community |
| Semgrep | Latest | returntocorp/semgrep:latest |
| Bandit | Latest | cytopia/bandit:latest |
| Dependency-Check | 9.0.9 | owasp/dependency-check:9.0.9 |
| Syft | Latest | anchore/syft:latest |
| Grype | Latest | anchore/grype:latest |
| Gitleaks | Latest | zricethezav/gitleaks:latest |
| Detect-Secrets | Latest | python:3.11-slim + pip install |
| OWASP ZAP | 2.14.0 | owasp/zap2docker-stable:2.14.0 |
| Schemathesis | Latest | schemathesis/schemathesis:latest |
| Nuclei | Latest | projectdiscovery/nuclei:latest |
| Checkov | Latest | bridgecrew/checkov:latest |
| Prowler | Latest | toniblyx/prowler:latest |
| Terraform-Compliance | Latest | eerkunt/terraform-compliance:latest |
| Trivy | Latest | aquasec/trivy:latest |
| Dockle | Latest | goodwithtech/dockle:latest |

---

## Appendix B: Directory Structure

```
/opt/security-toolbox/
├── docker-compose.yml          # Main orchestration
├── .env                        # Environment secrets (git-ignored)
├── nginx/
│   ├── nginx.conf             # Reverse proxy config
│   └── ssl/                   # SSL certificates
├── defectdojo/
│   ├── docker-compose.yml     # DefectDojo specific
│   └── settings/              # Django settings
├── sonarqube/
│   ├── docker-compose.yml     # SonarQube specific
│   └── conf/                  # SonarQube config
├── scripts/
│   ├── backup.sh              # Backup automation
│   ├── restore.sh             # Disaster recovery
│   └── healthcheck.sh         # Monitoring
├── data/                      # Persistent volumes
│   ├── postgres/              # Database data
│   ├── defectdojo/            # DD uploads/media
│   ├── sonarqube/             # SQ data/plugins
│   └── reports/               # Scan results
└── config/                    # Tool configurations
    ├── semgrep/
    ├── nuclei/
    └── checkov/
```

---

**Document Version:** 1.0  
**Last Updated:** 2026-02-16  
**Architect:** Security Engineering Team  
**Status:** Ready for Implementation
