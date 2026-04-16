# 🪄 K3D Setup Wizard

[![Kubernetes](https://img.shields.io/badge/kubernetes-%23326ce5.svg?style=for-the-badge&logo=kubernetes&logoColor=white)](https://kubernetes.io/)
[![Docker](https://img.shields.io/badge/docker-%230db7ed.svg?style=for-the-badge&logo=docker&logoColor=white)](https://www.docker.com/)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg?style=for-the-badge)](https://opensource.org/licenses/MIT)

**Automated K3D Cluster deployment with Local DNS (Bind9), Automated TLS, and a full Monitoring Stack for Ubuntu environments.**

---

## 📋 Preview

This project is a "full-stack" infrastructure solution designed to transform any Ubuntu machine (home or lab) into a professional-grade Kubernetes environment. Forget about manual `/etc/hosts` configurations or invalid certificates.

### 🏗️ Lab Architecture

```mermaid
graph TD
    subgraph "Ubuntu Host"
        LXC[Bind9 DNS Container] 
        K3D[K3D Cluster]
        TRF[Traefik Ingress]
        
        K3D --> TRF
    end
    
    User[Your Laptop] -- "Accesses app.k8s.yourdomain.com" --> LXC
    LXC -- "Resolves to Host IP" --> TRF
    TRF -- "Routes to" --> Apps[Cluster Applications]
```

---

## 🛠️ Features

- **K3D Cluster**: Rapid deployment of memory-efficient multi-node clusters.
- **Bind9 DNS**: Authoritative DNS server running in an LXC container for automatic resolution of `.dev` or `.com` domains.
- **Auto TLS**: Cert-Manager pre-configured with an internal CA so your browser trusts all generated certificates.
- **Observability**: Full stack (Grafana, Prometheus, Loki) installed with a single click.
- **Enterprise Ready**: Includes private Harbor Registry and Traefik Ingress controllers.

---

## 🚀 Quick Start

### 1. Prerequisites
- **OS**: Ubuntu 20.04 or higher.
- **Hardware**: 8GB+ RAM recommended (can run with less depending on enabled features).

### 2. Step-by-Step

```bash
# 1. Clone the repository
git clone https://github.com/your-username/k3d-setup-wizard.git
cd k3d-setup-wizard

# 2. Configure your Lab (Important: Choose your domain and subdomain!)
nano configs/config.env

# 3. Start the Wizard
chmod +x wizard.sh
./wizard.sh
```

---

## ⚙️ Configuration (`config.env`)

All customization is handled in a single file. **Make sure to fill the placeholders** before running critical scripts (like the Cloudflare setup).

| Variable | Description | Example |
| :--- | :--- | :--- |
| `CLUSTER_NAME` | K3D Cluster identification | `my-lab` |
| `DOMAIN` | Your base domain | `my-lab.dev` |
| `SUBDOMAIN` | Subdomain for applications | `k8s` |
| `CLUSTER_CPU_LIMIT`| Host CPU limit | `4` |

---

## 🔐 Security and Sanitization

This repository was built following security best practices:
- **Zero Secrets**: No real tokens or passwords are stored in the Git history.
- **Gitignore**: Certificate files and your custom `config.env` are ignored by default.
- **Modular**: Isolated scripts so you only activate what you need.

---

## 🧹 Cleanup

Want to start from scratch? The wizard includes a total cleanup option, or you can run the script directly:
```bash
./scripts/cleanup.sh
```

---

## 🤝 Contribution

Contributions are what make the open-source community an amazing place to learn and create. Feel free to open Issues or submit Pull Requests!

---

**Developed with ❤️ for the DevOps community.**