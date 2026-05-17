# Monitoring Deployment

## Variables

- `vault_influxdb_username`: pick an initial admin username before deployment
- `vault_influxdb_password`: pick an initial admin password before deployment
- `vault_influxdb_org`: choose a fixed org name before deployment, for example `nas`
- `vault_influxdb_bucket`: choose a fixed bucket name before deployment, for example `nas`
- `vault_influxdb_token`: create a token string now and use it in Telegraf/Grafana provisioning
- `vault_grafana_admin_user`: choose an initial Grafana admin username before deployment
- `vault_grafana_admin_password`: choose an initial Grafana admin password before deployment
- `vault_ntfy_url`: `ntfy` base URL, supports full URL such as `https://ntfy.example.com` or `http://1.2.3.4:54769`
- `vault_ntfy_topic`: unified alert topic name, for example `nas-alerts`
- `vault_tailscale_login_server`: Headscale control server URL for the cloud watchdog host
- `vault_tailscale_auth_key`: reusable or preauth key for the cloud watchdog host
- `vault_tailscale_nas_url`: NAS tailnet-reachable address, for example `100.x.y.z`
- `cloud_watchdog.tailscale_install_method`: leave as `script` to use the official Tailscale installer on the cloud host

## Files

- Vault secrets: `inventory/nas/group_vars/all/vault.yml`
- NAS service config: `inventory/nas/group_vars/nas.yml`
- Cloud relay config: `inventory/nas/group_vars/cloud.yml`

`cloud` 上的 `ntfy` 使用 `ports` 直暴露，不走 Traefik，因此不需要 `hostname` / `base_domain`。

## Deploy

1. Fill `inventory/nas/group_vars/all/vault.yml` with the initial values above.

```bash
ansible-vault edit inventory/nas/group_vars/all/vault.yml
```

2. If this is a fresh NAS install, run the installer once:

```bash
ansible-playbook playbooks/nas.yml -l installer --tags install
```

3. On the NAS host, apply the base configuration and health endpoint:

```bash
ansible-playbook playbooks/nas.yml -l nas --tags nas_config
```

4. On the NAS host, deploy monitoring and backup services:

```bash
ansible-playbook playbooks/nas.yml -l nas --tags influxdb,grafana,telegraf,restic
```

5. If you want the Immich alert to be meaningful, deploy Immich too:

```bash
ansible-playbook playbooks/nas.yml -l nas --tags immich
```

6. On the cloud host, deploy the relay and watchdog:

```bash
ansible-playbook playbooks/nas.yml -l cloud --tags ntfy,cloud_watchdog
```

## First Verification

7. Verify the endpoints and services:

```bash
curl -fsS http://127.0.0.1:8088/healthz
curl -fsS http://<cloud-ip>:54769/v1/health
docker ps
```

Check Telegraf container:

```bash
docker logs telegraf --tail 50
```

Check Grafana alert provisioning files:

```bash
ls -R /home/nas/container/grafana/provisioning
```

Check that Grafana can publish to `ntfy`:

```bash
curl -fsS -X POST -d "manual test" "${VAULT_NTFY_URL}/${VAULT_NTFY_TOPIC}"
```

Check the backup freshness stamp after at least one successful backup:

```bash
docker exec resticprofile_backup ls /cache/*.last_success_epoch
```

## Included Alerts

- NAS CPU above 80% for 5 minutes
- NAS memory above 90% for 5 minutes
- NAS root filesystem above 85% for 5 minutes
- NAS ZFS pool not ONLINE
- NAS `healthz` probe failure for 2 minutes
- Docker running container count below 3 for 5 minutes
- Immich local API probe failure for 2 minutes
- Backup freshness older than 48 hours

## Notes

- `cloud_watchdog` remains only as a full-machine outage relay.
- Daily monitoring remains local to NAS to keep the cloud host small.
- `zpool_health` is already collected by Telegraf and can be promoted to a Grafana alert rule next.
