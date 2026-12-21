set -euo pipefail
for stage in dev staging prod; do
  play=(ansible-playbook -i "ops/$stage.ini" ops/configure.yml)
  "${play[@]}"
  "${play[@]}" | grep -E 'changed=0 .*failed=0'
  rc=0
  printf '{"ms":300,"status":200}\n%.0s' {1..20} | "build/$stage/check" > build/event || rc=$?
  jq -e --arg stage "$stage" '.environment == $stage' build/event
  if [[ $stage == prod ]]; then test "$rc" = 1; else test "$rc" = 0; fi
done
