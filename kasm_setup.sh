#!/bin/bash
# Kasm Workspaces Installation and Custom macOS Workspace Configuration

set -e

echo "======================================"
echo "Kasm Workspaces Setup for macOS VM"
echo "======================================"

# Install dependencies
echo "Installing dependencies..."
sudo pacman -S --needed docker docker-compose nginx certbot certbot-nginx

# Enable and start Docker
sudo systemctl enable docker
sudo systemctl start docker

# Download and install Kasm
cd /tmp
wget https://kasm-static-content.s3.amazonaws.com/kasm_release_1.15.0.06fdc8.tar.gz
tar -xf kasm_release_1.15.0.06fdc8.tar.gz
sudo bash kasm_release/install.sh

# Get Kasm credentials
echo ""
echo "======================================"
echo "Kasm Installation Complete!"
echo "Default credentials saved to:"
cat /opt/kasm/current/conf/.config_credentials
echo "======================================"

# Create custom macOS workspace configuration
echo "Creating custom macOS workspace..."

cat > /tmp/macos-workspace.json <<'EOF'
{
  "friendly_name": "macOS Sequoia Desktop",
  "description": "Full macOS Sequoia desktop with GPU passthrough",
  "docker_registry": "https://index.docker.io/v1/",
  "name": "kasmweb/macos-sequoia:latest",
  "image_src": "img/thumbnails/macos.png",
  "run_config": {
    "hostname": "macos-sequoia",
    "user": "kasm-user",
    "ports": {
      "5900/tcp": 5900
    },
    "environment": {
      "VNC_PW": "password",
      "CUSTOM_RES_W": "1920",
      "CUSTOM_RES_H": "1080"
    }
  },
  "exec_config": {
    "first_launch": {
      "user": "root",
      "privileged": true,
      "cmd": "bash -c 'echo Starting macOS VNC bridge...'"
    }
  },
  "categories": ["Desktop"],
  "require_gpu": false
}
EOF

# Create Dockerfile for custom Kasm macOS image
mkdir -p ~/kasm-macos-image
cat > ~/kasm-macos-image/Dockerfile <<'EOF'
FROM kasmweb/core-ubuntu-focal:1.15.0

USER root

# Install VNC client and tools
RUN apt-get update && apt-get install -y \
    tigervnc-viewer \
    x11vnc \
    novnc \
    websockify \
    net-tools \
    && rm -rf /var/lib/apt/lists/*

# Setup VNC forwarding to macOS VM
COPY start-vnc-bridge.sh /dockerstartup/start-vnc-bridge.sh
RUN chmod +x /dockerstartup/start-vnc-bridge.sh

# Expose ports
EXPOSE 5900 6901

ENTRYPOINT ["/dockerstartup/start-vnc-bridge.sh"]
EOF

# Create VNC bridge script
cat > ~/kasm-macos-image/start-vnc-bridge.sh <<'EOF'
#!/bin/bash
# Bridge Kasm to macOS VM VNC

MACOS_VM_IP="${MACOS_VM_IP:-192.168.122.100}"
MACOS_VNC_PORT="${MACOS_VNC_PORT:-5900}"

echo "Starting VNC bridge to macOS VM at $MACOS_VM_IP:$MACOS_VNC_PORT"

# Start websockify to bridge VNC to websockets for Kasm
websockify --web=/usr/share/novnc 6901 $MACOS_VM_IP:$MACOS_VNC_PORT &

# Keep container running
tail -f /dev/null
EOF

# Build custom image
echo "Building custom Kasm macOS image..."
cd ~/kasm-macos-image
docker build -t kasmweb/macos-sequoia:latest .

echo ""
echo "======================================"
echo "Setup Complete!"
echo ""
echo "Next steps:"
echo "1. Access Kasm at https://$(hostname -I | awk '{print $1}'):443"
echo "2. Login with admin credentials"
echo "3. Go to Admin -> Workspaces -> Add Workspace"
echo "4. Use the JSON configuration in /tmp/macos-workspace.json"
echo "5. Set environment variable MACOS_VM_IP to your VM's IP"
echo "======================================"
