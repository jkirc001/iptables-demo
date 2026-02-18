#!/bin/bash
# Web server rules script

# Variables to be used in the script
TCC="TCC_PUBLIC_IP"
FW_INT="FW_INT_PUBLIC_IP"

# Clean up existing rules
iptables -F
iptables -X

# Default policies open
iptables -P INPUT ACCEPT
iptables -P OUTPUT ACCEPT
iptables -P FORWARD ACCEPT

# Allow loopback traffic
iptables -A INPUT -i lo -j ACCEPT

# Allow established connections
iptables -A INPUT -m state --state ESTABLISHED,RELATED -j ACCEPT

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

# Allow HTTP/HTTPS traffic from FW_INT
iptables -A INPUT -p tcp --dport 80 -s $FW_INT -j ACCEPT
iptables -A INPUT -p tcp --dport 443 -s $FW_INT -j ACCEPT

# Log and DROP all other traffic
iptables -A INPUT -j LOG --log-prefix "UNAUTHORIZED_TRAFFIC: "
iptables -A INPUT -j DROP   

echo "Web server rules applied successfully"
