terraform {
  required_version = ">= 1.0"
  required_providers {
    openstack = {
      source  = "terraform-provider-openstack/openstack"
      version = "~> 1.54.0"
    }
  }
}

# Variables
variable "openstack_region" {
  description = "OpenStack region"
  type        = string
  default     = "RegionOne"
}

variable "project_name" {
  description = "Project name for naming resources"
  type        = string
  default     = "kypo-security-toolbox"
}

variable "image_name" {
  description = "OS image name - MUST BE EXACT from: openstack image list"
  type        = string
  default     = "Ubuntu-Noble-24.04"  # UPDATE THIS TO MATCH YOUR OPENSTACK!
}

variable "flavor_name" {
  description = "Instance flavor"
  type        = string
  default     = "security.toolbox.production"  # 8 vCPU, 32GB RAM, 500GB disk
}

variable "network_name" {
  description = "Network name for the instance"
  type        = string
  default     = "default"  # UPDATE THIS TO MATCH YOUR NETWORK!
}

variable "key_pair_name" {
  description = "SSH key pair name"
  type        = string
  default     = "my-keypair"  # UPDATE THIS TO MATCH YOUR SSH KEY!
}

variable "floating_ip_pool" {
  description = "Floating IP pool name"
  type        = string
  default     = "public"  # UPDATE THIS TO MATCH YOUR EXTERNAL NETWORK!
}

variable "allowed_ssh_cidr" {
  description = "CIDR block allowed for SSH access"
  type        = string
  default     = "0.0.0.0/0"  # CHANGE THIS TO YOUR IP FOR SECURITY!
}

# Data sources
data "openstack_images_image_v2" "ubuntu" {
  name        = var.image_name
  most_recent = true
}

data "openstack_networking_network_v2" "network" {
  name = var.network_name
}

# Security Group
resource "openstack_networking_secgroup_v2" "security_toolbox" {
  name        = "${var.project_name}-secgroup"
  description = "Security group for security toolbox instance"
}

# SSH access
resource "openstack_networking_secgroup_rule_v2" "ssh" {
  direction         = "ingress"
  ethertype         = "IPv4"
  protocol          = "tcp"
  port_range_min    = 22
  port_range_max    = 22
  remote_ip_prefix  = var.allowed_ssh_cidr
  security_group_id = openstack_networking_secgroup_v2.security_toolbox.id
  description       = "SSH access"
}

# HTTP access
resource "openstack_networking_secgroup_rule_v2" "http" {
  direction         = "ingress"
  ethertype         = "IPv4"
  protocol          = "tcp"
  port_range_min    = 80
  port_range_max    = 80
  remote_ip_prefix  = "0.0.0.0/0"
  security_group_id = openstack_networking_secgroup_v2.security_toolbox.id
  description       = "HTTP access"
}

# HTTPS access
resource "openstack_networking_secgroup_rule_v2" "https" {
  direction         = "ingress"
  ethertype         = "IPv4"
  protocol          = "tcp"
  port_range_min    = 443
  port_range_max    = 443
  remote_ip_prefix  = "0.0.0.0/0"
  security_group_id = openstack_networking_secgroup_v2.security_toolbox.id
  description       = "HTTPS access"
}

# Allow all outbound
resource "openstack_networking_secgroup_rule_v2" "outbound" {
  direction         = "egress"
  ethertype         = "IPv4"
  security_group_id = openstack_networking_secgroup_v2.security_toolbox.id
  description       = "Allow all outbound traffic"
}

# Cloud-init configuration
locals {
  cloud_init = <<-EOT
    #cloud-config
    package_update: true
    package_upgrade: true
    
    packages:
      - docker.io
      - docker-compose
      - git
      - curl
      - wget
      - jq
      - python3-pip
      - fail2ban
      - ufw
    
    write_files:
      - path: /etc/sysctl.d/99-sonarqube.conf
        content: |
          vm.max_map_count=524288
          fs.file-max=131072
        permissions: '0644'
      
      - path: /etc/security/limits.d/99-sonarqube.conf
        content: |
          sonarqube   -   nofile   131072
          sonarqube   -   nproc    8192
        permissions: '0644'
    
    runcmd:
      # Apply sysctl settings
      - sysctl -p /etc/sysctl.d/99-sonarqube.conf
      
      # Add user to docker group
      - usermod -aG docker ubuntu
      
      # Configure firewall
      - ufw --force enable
      - ufw allow 22/tcp
      - ufw allow 80/tcp
      - ufw allow 443/tcp
      
      # Create directory structure
      - mkdir -p /opt/security-toolbox/{data,config,scripts,nginx,reports}
      - mkdir -p /opt/security-toolbox/data/{postgres,defectdojo,sonarqube,redis,reports}
      - chown -R ubuntu:ubuntu /opt/security-toolbox
      
      # Enable and start Docker
      - systemctl enable docker
      - systemctl start docker
      
      # Install Docker Compose v2
      - curl -L "https://github.com/docker/compose/releases/latest/download/docker-compose-linux-x86_64" -o /usr/local/bin/docker-compose
      - chmod +x /usr/local/bin/docker-compose
      
      # Configure fail2ban
      - systemctl enable fail2ban
      - systemctl start fail2ban
      
      # Set up log rotation
      - |
        cat > /etc/logrotate.d/security-toolbox <<'EOF'
        /opt/security-toolbox/logs/*.log {
          daily
          rotate 30
          compress
          delaycompress
          notifempty
          create 0644 ubuntu ubuntu
          sharedscripts
        }
        EOF
      
      # Create deployment marker
      - echo "Security Toolbox instance ready" > /opt/security-toolbox/READY
      - echo "Deployed at: $(date)" >> /opt/security-toolbox/READY
    
    final_message: "Security Toolbox instance is ready after $UPTIME seconds"
  EOT
}

# Instance
resource "openstack_compute_instance_v2" "security_toolbox" {
  name            = "${var.project_name}-instance"
  image_id        = data.openstack_images_image_v2.ubuntu.id
  flavor_name     = var.flavor_name
  key_pair        = var.key_pair_name
  security_groups = [openstack_networking_secgroup_v2.security_toolbox.name]
  user_data       = local.cloud_init

  network {
    uuid = data.openstack_networking_network_v2.network.id
  }

  block_device {
    uuid                  = data.openstack_images_image_v2.ubuntu.id
    source_type           = "image"
    destination_type      = "local"
    boot_index            = 0
    delete_on_termination = true
  }

  metadata = {
    Environment = "production"
    Purpose     = "security-toolbox"
    ManagedBy   = "opentofu"
  }

  lifecycle {
    ignore_changes = [
      user_data,  # Prevent recreation on cloud-init changes
    ]
  }
}

# Floating IP
resource "openstack_networking_floatingip_v2" "security_toolbox" {
  pool = var.floating_ip_pool
}

# Associate Floating IP
resource "openstack_compute_floatingip_associate_v2" "security_toolbox" {
  floating_ip = openstack_networking_floatingip_v2.security_toolbox.address
  instance_id = openstack_compute_instance_v2.security_toolbox.id
}

# Outputs
output "instance_id" {
  description = "OpenStack instance ID"
  value       = openstack_compute_instance_v2.security_toolbox.id
}

output "private_ip" {
  description = "Private IP address"
  value       = openstack_compute_instance_v2.security_toolbox.network[0].fixed_ip_v4
}

output "public_ip" {
  description = "Public (Floating) IP address"
  value       = openstack_networking_floatingip_v2.security_toolbox.address
}

output "ssh_command" {
  description = "SSH command to connect to the instance"
  value       = "ssh ubuntu@${openstack_networking_floatingip_v2.security_toolbox.address}"
}

output "instance_name" {
  description = "Instance name"
  value       = openstack_compute_instance_v2.security_toolbox.name
}

output "security_group" {
  description = "Security group name"
  value       = openstack_networking_secgroup_v2.security_toolbox.name
}

output "next_steps" {
  description = "What to do next"
  value = <<-EOT
    
    ========================================
    Security Toolbox Instance Deployed!
    ========================================
    
    Public IP: ${openstack_networking_floatingip_v2.security_toolbox.address}
    
    Next Steps:
    1. Wait 2-3 minutes for cloud-init to complete
    2. SSH into the instance:
       ssh ubuntu@${openstack_networking_floatingip_v2.security_toolbox.address}
    
    3. Verify readiness:
       cat /opt/security-toolbox/READY
    
    4. Upload and run docker-compose.yml:
       scp docker-compose.yml ubuntu@${openstack_networking_floatingip_v2.security_toolbox.address}:/opt/security-toolbox/
       ssh ubuntu@${openstack_networking_floatingip_v2.security_toolbox.address}
       cd /opt/security-toolbox
       docker-compose up -d
    
    5. Access services:
       - DefectDojo: http://${openstack_networking_floatingip_v2.security_toolbox.address}
       - SonarQube: http://${openstack_networking_floatingip_v2.security_toolbox.address}:9000
    
    ========================================
  EOT
}
