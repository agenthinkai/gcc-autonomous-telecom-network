#!/bin/bash
# ============================================================
# vEPC Initialization — Open5GS on Ubuntu 22.04 LTS
# GCC In-Country Cloud Instance
# ============================================================

# Exit on any error
set -e

# Command 1: Update system packages and install prerequisites
echo "[1/10] Updating system packages and installing prerequisites..."
sudo apt-get update && sudo apt-get upgrade -y && \
sudo apt-get install -y software-properties-common curl wget gnupg2 \
  net-tools iproute2 iptables nftables

# Command 2: Add the Open5GS official PPA repository
echo "[2/10] Adding Open5GS repository..."
sudo add-apt-repository -y ppa:open5gs/latest && \
sudo apt-get update

# Command 3: Install Open5GS (includes all EPC/5GC network functions)
echo "[3/10] Installing Open5GS..."
sudo apt-get install -y open5gs

# Command 4: Install MongoDB (required for HSS/UDR subscriber database)
echo "[4/10] Installing and starting MongoDB..."
sudo apt-get install -y mongodb-org && \
sudo systemctl start mongod && \
sudo systemctl enable mongod

# Command 5: Install Node.js and the Open5GS WebUI for subscriber management
echo "[5/10] Installing Open5GS WebUI..."
sudo apt-get install -y nodejs npm && \
curl -fsSL https://open5gs.org/open5gs/assets/webui/install | sudo -E bash -

# Command 6: Configure the PLMN ID in the MME/AMF configuration
echo "[6/10] Configuring PLMN ID (Etisalat UAE)..."
# Replace 999 (MCC) and 70 (MNC) with your GCC operator PLMN values
# UAE Etisalat: MCC=424, MNC=02 | UAE du: MCC=424, MNC=03
# STC KSA: MCC=420, MNC=01 | Zain KSA: MCC=420, MNC=07
sudo sed -i 's/mcc: 999/mcc: 424/' /etc/open5gs/mme.yaml && \
sudo sed -i 's/mnc: 70/mnc: 02/' /etc/open5gs/mme.yaml

# Command 7: Configure the SGW-U (S-GW User Plane) with the correct interface
echo "[7/10] Configuring network interfaces..."
# Replace 'ens3' with the actual network interface name on your cloud instance
IFACE=$(ip route | grep default | awk '{print $5}') && \
sudo sed -i "s/dev: lo/dev: $IFACE/" /etc/open5gs/sgwu.yaml && \
sudo sed -i "s/dev: lo/dev: $IFACE/" /etc/open5gs/upf.yaml

# Command 8: Enable IP forwarding and configure NAT for UE internet access
echo "[8/10] Enabling IP forwarding and NAT..."
sudo sysctl -w net.ipv4.ip_forward=1 && \
echo "net.ipv4.ip_forward=1" | sudo tee -a /etc/sysctl.conf && \
sudo iptables -t nat -A POSTROUTING -s 10.45.0.0/16 ! -o ogstun -j MASQUERADE

# Command 9: Start all Open5GS EPC/5GC network function services
echo "[9/10] Starting all Open5GS services..."
for service in mmed sgwcd sgwud smfd amfd ausfd udmd pcfd nssfd bsfd udrd \
               upfd pcsd; do
  sudo systemctl start open5gs-${service} 2>/dev/null || true
done && \
sudo systemctl start open5gs-webui

# Command 10: Verify all services are running and display status summary
echo "[10/10] Verifying services and displaying status..."
echo "=== Open5GS vEPC Service Status ===" && \
sudo systemctl list-units 'open5gs-*' --state=active --no-pager && \
echo "" && \
echo "=== MongoDB Status ===" && \
sudo systemctl status mongod --no-pager -l && \
echo "" && \
echo "=== WebUI Access ===" && \
echo "Open5GS WebUI: http://$(hostname -I | awk '{print $1}'):3000" && \
echo "Default credentials: admin / 1423"

echo "

Initialization Complete."
