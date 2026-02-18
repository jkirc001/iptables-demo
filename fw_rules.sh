#!/bin/bash
# Firewall script

# Variables to be used in the script
TCC="TCC_PUBLIC_IP"
FW_EXT="FW_EXT_PUBLIC_IP"
WEB_INT="WEB_INT_IP" 

# Clean up existing rules
iptables -F
iptables -t nat -F
iptables -X             # Delete all chains

# Enable ip forwarding
sysctl -w net.ipv4.ip_forward=1 # persistently set the ip_forwarding value

# Default policies open
iptables -P INPUT ACCEPT
iptables -P FORWARD ACCEPT
iptables -P OUTPUT ACCEPT   # Allow all outbound traffic

# allow loopback traffic
iptables -A INPUT -i lo -j ACCEPT

# Allow established connections
iptables -A INPUT -m state --state ESTABLISHED,RELATED -j ACCEPT
iptables -A FORWARD -m state --state ESTABLISHED,RELATED -j ACCEPT

# Log and limit SSH attempts from only TCC (5/min, 10/burst - arbitrary number)
iptables -A INPUT -p tcp -s $TCC --dport 22 \
        -m limit --limit 5/min --limit-burst 10 \
        -j LOG --log-prefix "SSH_TCC_LOGIN: " 

# Allow SSH access from TCC
iptables -A INPUT -p tcp --dport 22 -s $TCC -j ACCEPT

# Log unauthorized SSH attempts (5/min, 10/burst - arbitrary number)
iptables -A INPUT -p tcp --dport 22 \
        -m limit --limit 5/min --limit-burst 10 \
        -j LOG --log-prefix "SSH_UNAUTH_ATTEMPT: " 

# Drop unauthorized SSH attempts
iptables -A INPUT -p tcp --dport 22 -j DROP 

# Port forwarding for web server
iptables -t nat -A PREROUTING -i eth0-p tcp --dport 80 \
    -j DNAT --to-destination $WEB_INT:80

iptables -t nat -A PREROUTING -i eth0-p tcp --dport 443 \
    -j DNAT --to-destination $WEB_INT:443

# Allow forwarding of web traffic to web server
iptables -A FORWARD -i eth0 -p tcp --dport 80 -d $WEB_INT -j ACCEPT
iptables -A FORWARD -i eth0 -p tcp --dport 443 -d $WEB_INT -j ACCEPT

# NAT web traffic to web server (SNAT)
iptables -t nat -A POSTROUTING -o eth0 -j SNAT --to-source $FW_EXT

echo "Firewall rules applied successfully"










