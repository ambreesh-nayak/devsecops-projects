set -eu
export GROUP=watch CLUSTER=staging STORAGE=artifacts REVISION=HEAD
export PROBE=observer ZONE=us-central1-a SERVICE=watch REGION=us-central1
az() {
  case "$1 $2" in
    'aks show') echo "$AKS" ;;
    'storage blob') echo "$EXISTS" ;;
    *) return 2 ;;
  esac
}
gcloud() {
  case "$1 $2" in
    'compute instances') echo "$VM" ;;
    'run services') printf '{"status":{"conditions":[{"type":"Ready","status":"%s"}]}}' "$READY" ;;
    *) return 2 ;;
  esac
}
export -f az gcloud
AKS=Succeeded EXISTS=true bash cloud/preflight.sh azure
VM=RUNNING READY=True bash cloud/preflight.sh gcp
if AKS=Failed EXISTS=true bash cloud/preflight.sh azure; then exit 1; fi
if AKS=Succeeded EXISTS=false bash cloud/preflight.sh azure; then exit 1; fi
if VM=STOPPED READY=True bash cloud/preflight.sh gcp; then exit 1; fi
if VM=RUNNING READY=False bash cloud/preflight.sh gcp; then exit 1; fi
