# Postmortem (drill): 40% of requests failing

This was a practice drill in a lab. The fault was injected on purpose and no real users were affected.

## Summary
The service returned HTTP 500 for about 40% of requests. The alert paged the on-call channel and the
responder rolled the fault back automatically.

## Impact
865 test requests failed.

## Timeline (UTC, 13 December 2026)
| Time | Event |
|---|---|
| 17:55:19 | Fault injected |
| +42 s | HighErrorRate reached on-call; rollback ran |
| +102 s | Alert cleared |

## Root cause
The error switch was turned on by the drill script.

## What went well
- Detected in under a minute without anyone watching a dashboard.
- One page was sent, with a link to its runbook.

## What went poorly
- The alert stayed firing for about 60 s after the fix, because it looks at a 1-minute window.
- The responder rolls back on any alert, including warnings. A real system should not do that unchecked.

## Action items
| Action | Owner | Due |
|---|---|---|
| Auto-rollback only for critical alerts | Ambareesh | open |
| Try a two-window burn-rate alert against an SLO | Ambareesh | open |
| Send pages to a real Slack or PagerDuty test channel | Ambareesh | open |
