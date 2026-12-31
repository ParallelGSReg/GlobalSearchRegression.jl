<!-- No H1: GitHub renders this into the PR body, where a top-level heading
     would outrank the PR title. -->
<!-- markdownlint-disable-next-line MD041 -->
## Summary

-

## Related

<!-- Closes #N (the issue this PR completes) or Refs #N (one it only advances) -->

## Acceptance criteria

<!-- Copied from the issue. Check each one only when verified, and say how. -->

- [ ]

## Results

<!-- Does any coefficient, criterion, test statistic, best model or default change?
     If so: the case, the values before and after, and why. Otherwise: "No change in results". -->

## Checklist

<!-- Mark n/a what does not apply. -->

- [ ] `make check` and `make test` pass locally and in CI
- [ ] Tests assert the new behavior's results, with the source of the expected values
- [ ] README, docs and `CHANGELOG.md` describe the change; exported names have docstrings; a decision has its ADR
- [ ] Public API changes follow semver (guardrail 5); no new runtime dependency without approval
- [ ] No secrets, personal data, or tool attribution in the diff, commits, or this PR

## Notes

<!-- risks, follow-ups, semver impact -->
