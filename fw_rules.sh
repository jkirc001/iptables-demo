#!/bin/bash

TCC="TCC_PUBLIC_IP"
FW_EXT="FW_EXT_PUBLIC_IP"
WEB_INT="WEB_INT_IP"

iptables -F
iptables -t nat -F
iptables -X

sysctl -w net.ipv4.ip_forward=1

iptables -P INPUT ACCEPT
iptables -P FORWARD ACCEPT
iptables -P OUTPUT ACCEPT

iptables -A INPUT -i lo -j ACCEPT -m comment --comment "allow loopback"
iptables -A INPUT -m state --state ESTABLISHED,RELATED -j ACCEPT -m comment --comment "established related"
iptables -A FORWARD -m state --state ESTABLISHED,RELATED -j ACCEPT -m comment --comment "established related"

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

iptables -t nat -A PREROUTING -i eth0 -p tcp --dport 80 \
    -m comment --comment "DNAT HTTP to web server" \
    -j DNAT --to-destination $WEB_INT:80

iptables -t nat -A PREROUTING -i eth0 -p tcp --dport 443 \
    -m comment --comment "DNAT HTTPS to web server" \
    -j DNAT --to-destination $WEB_INT:443

iptables -A FORWARD -i eth0 -p tcp --dport 80 -d $WEB_INT -j ACCEPT -m comment --comment "forward HTTP to web"
iptables -A FORWARD -i eth0 -p tcp --dport 443 -d $WEB_INT -j ACCEPT -m comment --comment "forward HTTPS to web"

iptables -t nat -A POSTROUTING -o eth0 -m comment --comment "SNAT outbound" -j SNAT --to-source $FW_EXT

echo "Firewall rules applied successfully"
