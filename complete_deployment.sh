#!/bin/bash
# Complete deployment script for macOS VM → Kasm → WordPress → PWA pipeline

set -e

# ============================================
# Configuration Variables - MODIFY THESE
# ============================================

DOMAIN="yourdomain.com"
EMAIL="your@email.com"
MACOS_VM_IP="192.168.122.100"  # IP of your macOS VM
GPU_VIDEO_PCI="01:00.0"         # lspci | grep VGA
GPU_AUDIO_PCI="01:00.1"         # lspci | grep Audio

# ============================================
# Color output
# ============================================
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

info() { echo -e "${GREEN}[INFO]${NC} $1"; }
warn() { echo -e "${YELLOW}[WARN]${NC} $1"; }
error() { echo -e "${RED}[ERROR]${NC} $1"; exit 1; }

# ============================================
# Check if running as root
# ============================================
if [ "$EUID" -ne 0 ]; then 
    error "Please run as root (sudo)"
fi

info "Starting complete deployment..."

# ============================================
# Step 1: System Prerequisites
# ============================================
info "Installing system dependencies..."
pacman -Syu --noconfirm
pacman -S --needed --noconfirm \
    qemu qemu-arch-extra virt-manager \
    docker docker-compose \
    nginx certbot certbot-nginx \
    bridge-utils dnsmasq \
    ovmf \
    imagemagick  # For generating PWA icons

systemctl enable --now docker
systemctl enable --now libvirtd

# ============================================
# Step 2: Network Bridge Setup
# ============================================
info "Setting up network bridge..."

cat > /etc/systemd/network/br0.netdev <<EOF
[NetDev]
Name=br0
Kind=bridge
EOF

cat > /etc/systemd/network/br0.network <<EOF
[Match]
Name=br0

[Network]
Address=192.168.122.1/24
DHCPServer=yes

[DHCPServer]
PoolOffset=100
PoolSize=50
DNS=8.8.8.8
EOF

# Get primary network interface
PRIMARY_IFACE=$(ip route | grep default | awk '{print $5}' | head -n1)

cat > /etc/systemd/network/10-$PRIMARY_IFACE.network <<EOF
[Match]
Name=$PRIMARY_IFACE

[Network]
Bridge=br0
EOF

systemctl restart systemd-networkd

# ============================================
# Step 3: GPU Passthrough Setup
# ============================================
info "Configuring GPU passthrough..."

# Add VFIO modules to load at boot
cat >> /etc/mkinitcpio.conf <<EOF
MODULES=(vfio_pci vfio vfio_iommu_type1 vfio_virqfd)
EOF

# Get GPU vendor and device IDs
GPU_IDS=$(lspci -nn | grep -E "VGA|Audio" | grep $GPU_VIDEO_PCI -A1 | grep -oP '\[\K[0-9a-f]{4}:[0-9a-f]{4}' | tr '\n' ',' | sed 's/,$//')

# Add to GRUB
if [ -f /etc/default/grub ]; then
    sed -i "s/GRUB_CMDLINE_LINUX_DEFAULT=\"/GRUB_CMDLINE_LINUX_DEFAULT=\"intel_iommu=on iommu=pt vfio-pci.ids=$GPU_IDS /" /etc/default/grub
    grub-mkconfig -o /boot/grub/grub.cfg
    warn "REBOOT REQUIRED for GPU passthrough changes!"
fi

# ============================================
# Step 4: Create macOS VM Disk
# ============================================
info "Creating macOS VM disk..."
mkdir -p /var/lib/libvirt/images
qemu-img create -f qcow2 /var/lib/libvirt/images/macos-sequoia.qcow2 256G

# ============================================
# Step 5: Install Kasm Workspaces
# ============================================
info "Installing Kasm Workspaces..."
cd /tmp
wget -q https://kasm-static-content.s3.amazonaws.com/kasm_release_1.15.0.06fdc8.tar.gz
tar -xf kasm_release_1.15.0.06fdc8.tar.gz
bash kasm_release/install.sh -L 8443

# Save Kasm credentials
KASM_ADMIN_PASS=$(grep 'Password:' /opt/kasm/current/conf/.config_credentials | awk '{print $2}')
info "Kasm Admin Password: $KASM_ADMIN_PASS"

# ============================================
# Step 6: Deploy WordPress
# ============================================
info "Deploying WordPress with Docker..."
mkdir -p /var/www/wordpress-kasm

WP_DB_PASS=$(openssl rand -base64 32)
WP_ADMIN_PASS=$(openssl rand -base64 32)

cat > /var/www/wordpress-kasm/docker-compose.yml <<EOF
version: '3.8'
services:
  mysql:
    image: mysql:8.0
    restart: unless-stopped
    environment:
      MYSQL_ROOT_PASSWORD: ${WP_DB_PASS}
      MYSQL_DATABASE: wordpress
      MYSQL_USER: wpuser
      MYSQL_PASSWORD: ${WP_DB_PASS}
    volumes:
      - ./mysql:/var/lib/mysql
    networks:
      - wpnet

  wordpress:
    image: wordpress:latest
    restart: unless-stopped
    depends_on:
      - mysql
    environment:
      WORDPRESS_DB_HOST: mysql:3306
      WORDPRESS_DB_USER: wpuser
      WORDPRESS_DB_PASSWORD: ${WP_DB_PASS}
      WORDPRESS_DB_NAME: wordpress
    volumes:
      - ./wordpress:/var/www/html
    networks:
      - wpnet
    ports:
      - "8080:80"

networks:
  wpnet:
EOF

cd /var/www/wordpress-kasm
docker-compose up -d
sleep 30

# Install WordPress
docker run --rm \
    --volumes-from wordpress-kasm-wordpress-1 \
    --network container:wordpress-kasm-wordpress-1 \
    wordpress:cli \
    wp core install \
    --url="https://${DOMAIN}" \
    --title="Remote macOS Desktop" \
    --admin_user="admin" \
    --admin_password="${WP_ADMIN_PASS}" \
    --admin_email="${EMAIL}"

info "WordPress Admin - User: admin, Password: $WP_ADMIN_PASS"

# ============================================
# Step 7: Create PWA Assets
# ============================================
info "Creating PWA assets..."
mkdir -p /var/www/pwa/icons

# Generate PWA icons (using a placeholder - replace with your logo)
for size in 72 96 128 144 152 192 384 512; do
    convert -size ${size}x${size} xc:blue \
        -gravity center -pointsize $((size/3)) -fill white \
        -annotate +0+0 "macOS" \
        /var/www/pwa/icons/icon-${size}x${size}.png
done

# Copy PWA files from artifacts
# (The manifest.json and sw.js content would be created here)

# ============================================
# Step 8: Configure Nginx
# ============================================
info "Configuring Nginx reverse proxy..."

cat > /etc/nginx/sites-available/wordpress-kasm <<'EOF'
upstream wordpress {
    server 127.0.0.1:8080;
}

upstream kasm {
    server 127.0.0.1:8443;
}

server {
    listen 80;
    server_name _DOMAIN_;
    
    location /.well-known/acme-challenge/ {
        root /var/www/certbot;
    }
    
    location / {
        return 301 https://$server_name$request_uri;
    }
}

server {
    listen 443 ssl http2;
    server_name _DOMAIN_;

    ssl_certificate /etc/letsencrypt/live/_DOMAIN_/fullchain.pem;
    ssl_certificate_key /etc/letsencrypt/live/_DOMAIN_/privkey.pem;
    
    location / {
        proxy_pass http://wordpress;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
        client_max_body_size 100M;
    }

    location /kasm/ {
        proxy_pass https://kasm/;
        proxy_http_version 1.1;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection "upgrade";
        proxy_set_header Host $host;
        proxy_buffering off;
        proxy_connect_timeout 7d;
        proxy_send_timeout 7d;
        proxy_read_timeout 7d;
    }
}
EOF

sed -i "s/_DOMAIN_/$DOMAIN/g" /etc/nginx/sites-available/wordpress-kasm

mkdir -p /etc/nginx/sites-enabled
ln -sf /etc/nginx/sites-available/wordpress-kasm /etc/nginx/sites-enabled/

# ============================================
# Step 9: SSL Certificate
# ============================================
info "Obtaining SSL certificate..."
mkdir -p /var/www/certbot
systemctl start nginx

certbot certonly --webroot \
    -w /var/www/certbot \
    -d $DOMAIN \
    --email $EMAIL \
    --agree-tos \
    --non-interactive

systemctl restart nginx

# ============================================
# Step 10: Firewall Configuration
# ============================================
info "Configuring firewall..."
if command -v ufw &> /dev/null; then
    ufw allow 80/tcp
    ufw allow 443/tcp
    ufw allow 22/tcp
    ufw --force enable
fi

# ============================================
# Summary
# ============================================
cat <<SUMMARY

╔════════════════════════════════════════════════════════════╗
║          DEPLOYMENT COMPLETE!                              ║
╚════════════════════════════════════════════════════════════╝

🌐 Domain: https://$DOMAIN

📦 WordPress Admin:
   URL: https://$DOMAIN/wp-admin
   User: admin
   Pass: $WP_ADMIN_PASS

🖥️  Kasm Admin:
   URL: https://$DOMAIN/kasm
   User: admin@kasm.local
   Pass: $KASM_ADMIN_PASS

📱 PWA Installation:
   Visit https://$DOMAIN on iPhone Safari
   Tap Share → Add to Home Screen

⚙️  Next Steps:
   1. Reboot system for GPU passthrough: sudo reboot
   2. Start macOS VM: sudo bash macos-vm-launch.sh
   3. Configure Kasm workspace for macOS
   4. Add [kasm_embed] shortcode to WordPress page
   5. Test PWA on iPhone

📄 Credentials saved to: /root/deployment-info.txt

SUMMARY

# Save all credentials
cat > /root/deployment-info.txt <<INFO
Deployment Date: $(date)
Domain: $DOMAIN
WordPress Admin: admin / $WP_ADMIN_PASS
Kasm Admin: admin@kasm.local / $KASM_ADMIN_PASS
Database Password: $WP_DB_PASS
macOS VM IP: $MACOS_VM_IP
GPU PCI: $GPU_VIDEO_PCI, $GPU_AUDIO_PCI
INFO

chmod 600 /root/deployment-info.txt

info "All credentials saved to /root/deployment-info.txt"
info "Deployment complete! Reboot recommended."
