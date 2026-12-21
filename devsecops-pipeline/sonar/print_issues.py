"""Print SonarQube's issue search result (JSON on stdin) as one line per issue."""
import json
import sys

result = json.load(sys.stdin)
print(f"  {result['total']} open issue(s)")
for issue in result["issues"]:
    where = f"{issue['component'].split(':')[-1]}:{issue.get('line', '-')}"
    print(f"  {issue['severity']:9} {issue['type']:15} {where}  {issue['message']}")
