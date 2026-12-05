# Operations Runbook

## Gateway 5xx
1. Cloud Monitoring dashboard → which revision? Recent deploy → `gcloud run services update-traffic <svc> --to-revisions=<previous>=100`.
2. Logs: `resource.type="cloud_run_revision" severity>=ERROR`.
3. `guardrail_error` events → Model Armor reachability/quota (fail-closed returns 503).
4. DB errors → Cloud SQL CPU/connections; Redis errors → Memorystore status.
5. Provider errors (429/5xx from Vertex) → check quotas; fallbacks should absorb short incidents.

## High latency
- Check p95 per model alias in Cloud Trace.
- Check instance count vs `max_instances` and CPU.
- Check Redis cache hit rate; check Vertex AI quota throttling.

## Guardrail spike
1. BigQuery: find the team/key:
```sql
SELECT jsonPayload.team_id, jsonPayload.key_alias, jsonPayload.stage, COUNT(*) AS blocks
FROM `<project>.<dataset>.run_googleapis_com_stderr`
WHERE jsonPayload.event = 'guardrail_blocked'
  AND timestamp > TIMESTAMP_SUB(CURRENT_TIMESTAMP(), INTERVAL 1 HOUR)
GROUP BY 1,2,3 ORDER BY blocks DESC;
```
2. Attack suspected → block the key: `POST /key/block {"key": "<key>"}` (master key).
3. False positives → tune `prompt_injection_confidence` / RAI levels via PR.

## Rotate the master key
1. `gcloud secrets versions add <prefix>-<env>-litellm-master-key --data-file=-`
2. `gcloud run services update <svc> --region <r>` (new revision picks up `latest`).
3. Disable the old secret version.
> Never rotate `LITELLM_SALT_KEY` after data exists – it encrypts stored credentials.

## Model deprecation
1. Add the new version under the same alias in `litellm-config.yaml` (PR).
2. Run the eval set; compare quality/cost.
3. Merge → CI deploys a new revision. Apps don't change code because aliases are stable.

## DR
- Cloud SQL PITR: restore to a new instance, update the `database-url` secret, then redeploy.
- Gateway is stateless: redeploy from Terraform + last image.
