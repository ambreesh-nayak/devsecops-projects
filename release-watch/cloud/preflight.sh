#!/usr/bin/env bash
# Read-only preflight. Fail on CLI errors, absent bundles or unhealthy targets.
set -euo pipefail
case "${1:-}" in
  azure)
    cluster=$(az aks show -g "${GROUP:?}" -n "${CLUSTER:?}" --query provisioningState -o tsv)
    test "$cluster" = Succeeded
    blob=$(az storage blob exists --auth-mode login --account-name "${STORAGE:?}" \
      --container-name releases --name "${REVISION:?}.zip" --query exists -o tsv)
    test "$blob" = true
    ;;
  gcp)
    vm=$(gcloud compute instances describe "${PROBE:?}" --zone "${ZONE:?}" --format='value(status)')
    test "$vm" = RUNNING
    gcloud run services describe "${SERVICE:?}" --region "${REGION:?}" --format=json |
      jq -e 'any(.status.conditions[]; .type == "Ready" and .status == "True")' >/dev/null
    ;;
  *) echo 'Choose azure or gcp' >&2; exit 2 ;;
esac
