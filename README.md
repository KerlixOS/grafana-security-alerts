![Real-Time Security Alerts Overview](banner8p1.jpg)

# Real-Time Security Alerts Baseline (Grafana + Loki + Node Exporter)

A minimal, production-ready Alerting-as-Code baseline for Linux servers. Pairs directly with [`KerlixOS/loki-promtail-baseline`](https://github.com/KerlixOS/loki-promtail-baseline) and [`KerlixOS/linux-auditd-baseline`](https://github.com/KerlixOS/linux-auditd-baseline) to fire real-time Telegram alerts for SSH brute-force bursts, disk exhaustion, and unexpected host reboots.

## Architecture & Controls

- `SSH Brute-Force` — Fires when Loki `auth_logs` records more than 10 failed SSH logins within 5 minutes.
- `Disk Exhaustion` — Triggers before `/var/log` or root partitions hit full capacity (`>85%`) via Node Exporter + Prometheus.
- `Unexpected Reboot` — Alerts immediately when host uptime drops below 5 minutes (`time() - node_boot_time_seconds < 300`).
- `Alerting as Code` — All datasources, alert rules, and Telegram routing policies are provisioned from Git-tracked YAML files.
- `Zero-Trust Secrets` — Bot tokens and admin passwords are injected via `.env` and never committed to source control.

---

## Step 01 — Deploy the Isolated Alert Stack

![Step 01 Deploy Alert Stack](banner8p2.jpg)

Clone the repository, configure your `.env` secrets, and launch Grafana, Prometheus, and Node Exporter bound strictly to localhost:

```bash
git clone [https://github.com/KerlixOS/grafana-security-alerts.git](https://github.com/KerlixOS/grafana-security-alerts.git)
cd grafana-security-alerts
cp .env.example .env
chmod 600 .env
# Edit .env with your Grafana password, Telegram bot token, and chat ID
nano .env
docker compose up -d
docker compose ps
```

> **Production Note:** Keep ports `3000` and `9090` bound to `127.0.0.1` and access Grafana exclusively over WireGuard, Tailscale, or an authenticated TLS reverse proxy.

---

## Step 02 — Alert Rules as Code

![Step 02 Define Alert Rules](banner8p3.jpg)

Rules are provisioned automatically from `provisioning/alerting/alert-rules.yaml` with `for: 1m`, `severity: critical`, and `noDataState: OK` to eliminate false alert fatigue:

```promql
# 1. SSH Brute-Force (Loki LogQL)
expr: 'sum(count_over_time({job="auth_logs"} |~ "Failed (password|publickey)|Invalid user|Connection closed by authenticating user" [5m]))'

# 2. Disk Usage > 85% (PromQL)
(1 - (node_filesystem_avail_bytes{fstype!~"tmpfs|overlay|squashfs"} / node_filesystem_size_bytes{fstype!~"tmpfs|overlay|squashfs"})) * 100 > 85

# 3. Unexpected Reboot (PromQL)
time() - node_boot_time_seconds < 300
```

---

## Step 03 — Route to Telegram & Verify Live

![Step 03 Route and Test Alerts](banner8p4.jpg)

Verify Telegram delivery and fire a synthetic SSH brute-force burst against Loki without waiting for a real attack:

```bash
chmod +x test-alerts.sh

# Verify direct Telegram bot routing
./test-alerts.sh --test-telegram

# Push 12 synthetic failed SSH entries to Loki to test end-to-end rule firing
./test-alerts.sh --trigger-ssh
```
