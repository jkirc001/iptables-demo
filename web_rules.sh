#!/bin/bash

TCC="TCC_PUBLIC_IP"
FW_INT="FW_INT_PUBLIC_IP"

iptables -F
iptables -X

iptables -P INPUT ACCEPT
iptables -P OUTPUT ACCEPT
iptables -P FORWARD ACCEPT

iptables -A INPUT -i lo -j ACCEPT -m comment --comment "allow loopback"
iptables -A INPUT -m state --state ESTABLISHED,RELATED -j ACCEPT -m comment --comment "established related"

iptables -A INPUT -p tcp -s $TCC --dport 22 \
        -m limit --limit 5/min --limit-burst 10 \
        -m comment --comment "log SSH from TCC" \
        -j LOG --log-prefix "SSH_TCC_LOGIN: "

iptables -A INPUT -p tcp --dport 22 -s $TCC -j ACCEPT -m comment --comment "allow SSH from TCC"

iptables -A INPUT -p tcp --dport 22 \
        -m limit --limit 5/min --limit-burst 10 \
        -m comment --comment "log unauthorized SSH" \
        -j LOG --log-prefix "SSH_UNAUTH_ATTEMPT: "

iptables -A INPUT -p tcp --dport 22 -j DROP -m comment --comment "drop other SSH"

iptables -A INPUT -p tcp --dport 80 -s $FW_INT -j ACCEPT -m comment --comment "HTTP from firewall"
iptables -A INPUT -p tcp --dport 443 -s $FW_INT -j ACCEPT -m comment --comment "HTTPS from firewall"

iptables -A INPUT -j LOG --log-prefix "UNAUTHORIZED_TRAFFIC: " -m comment --comment "log unauthorized"
iptables -A INPUT -j DROP -m comment --comment "drop rest"

echo "Web server rules applied successfully"
