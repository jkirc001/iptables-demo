# iptables-demo

Demo firewall and web-server rules using `iptables`: a gateway (firewall) with port forwarding to an internal web server, SSH restricted to a trusted host (TCC), and outbound NAT.

## Scenario overview

- **Firewall** (`fw_rules.sh`): dual-homed box; external interface (`eth0`) faces the internet, internal interface connects to the LAN where the web server sits. It does DNAT for HTTP/HTTPS to the web server, and SNAT for outbound traffic.
- **Web server** (`web_rules.sh`): internal host; accepts HTTP/HTTPS only from the firewall’s internal IP and SSH only from TCC.
- **TCC**: trusted host allowed to SSH to both the firewall and the web server.

```mermaid
flowchart LR
    subgraph Internet
        Client["Web client"]
    end

    subgraph DMZ["Perimeter"]
        FW["Firewall\neth0: FW_EXT\nDNAT 80/443 → WEB_INT\nSNAT/MASQUERADE outbound"]
    end

    subgraph Internal["Internal LAN"]
        WEB["Web server\nWEB_INT\n80, 443 from FW only"]
    end

    TCC["TCC\n(SSH only)"]

    Client -->|"80/443"| FW
    FW -->|"80/443 forwarded"| WEB
    TCC -.->|"SSH 22"| FW
    TCC -.->|"SSH 22"| WEB
```

### Traffic flow (simplified)

1. **Inbound web**: Client → Firewall `eth0` (DNAT 80/443 → WEB_INT) → Web server. Reply: Web server → Firewall (reverse path) → Client; source is rewritten so the client sees FW_EXT.
2. **Outbound (e.g. web server going to internet)**: Internal host → Firewall → SNAT/MASQUERADE on `eth0` → Internet. Replies come back to FW_EXT and are un-NAT’d to the internal host.
3. **SSH**: Only TCC is allowed to connect to port 22 on the firewall and on the web server; other SSH is dropped (with optional logging/rate limiting).

## When to use MASQUERADE vs SNAT

Both rewrite the **source IP** of outbound packets so that replies can find their way back and be translated to the correct internal host. They differ in how that source IP is chosen.

| | **SNAT** | **MASQUERADE** |
|---|----------|----------------|
| **Typical use** | Gateway has a **static** external IP (e.g. datacenter, fixed business line). | Gateway gets its external IP via **DHCP** (e.g. home, small office, dynamic ISP). |
| **How it works** | You set the source explicitly: `--to-source $FW_EXT`. | No source needed: iptables uses the **current** IP of the outbound interface. |
| **If IP changes** | You must update the rule (or script) with the new IP. | No change needed; it always uses whatever IP the interface has. |
| **Example** | `iptables -t nat -A POSTROUTING -o eth0 -j SNAT --to-source 203.0.113.10` | `iptables -t nat -A POSTROUTING -o eth0 -j MASQUERADE` |

- **Use SNAT** when the firewall’s external IP is static and known (as in this demo with `$FW_EXT`). It’s explicit and slightly more efficient because the target is fixed.
- **Use MASQUERADE** when the external IP is assigned by DHCP and may change (e.g. consumer broadband). Then the rule stays valid across DHCP renewals without editing.

In this repo, `fw_rules.sh` uses **SNAT** with `$FW_EXT`; for a DHCP WAN you would replace that POSTROUTING rule with a MASQUERADE rule on the same interface instead.

## Scripts

| Script | Purpose |
|--------|--------|
| `fw_rules.sh` | Run on the firewall: forwarding, DNAT to web server, SNAT/MASQUERADE, SSH from TCC only. |
| `web_rules.sh` | Run on the web server: allow HTTP/HTTPS from firewall IP, SSH from TCC only; drop rest. |

## Variables to set

Before running, set (or export) in the environment or at the top of each script:

- **TCC**: Public IP of the trusted host allowed to SSH (e.g. `TCC_PUBLIC_IP`).
- **FW_EXT** / **FW_INT**: Firewall’s external and internal IPs (e.g. `FW_EXT_PUBLIC_IP`, `FW_INT_PUBLIC_IP` in `web_rules.sh`).
- **WEB_INT**: Internal IP of the web server (used in `fw_rules.sh` for DNAT).

## Usage

- Apply firewall rules (as root on the firewall):  
  `sudo ./fw_rules.sh`
- Apply web server rules (as root on the web server):  
  `sudo ./web_rules.sh`

Ensure `net.ipv4.ip_forward=1` is set on the firewall (the script sets it with `sysctl -w`; for persistence, configure it in `sysctl.conf` or your distro’s sysctl drop-in).
