---
id: CPN-010
title: Make backup and restore cover every file the rename writes
status: To Do
assignee: []
created_date: '2026-12-07T19:46:00Z'
labels:
  - bug
dependencies: []
priority: high
ordinal: 6000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
createBackup copies pubspec, android/, ios/ and lib/*.dart only. The imports step rewrites Dart files everywhere (test/, integration_test/, bin/), and custom replacements touch README.md and CHANGELOG.md, so a restore after a failure leaves those files changed.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 Backup includes every Dart file the imports step can touch, plus README.md and CHANGELOG.md when present
- [ ] #2 restoreBackup puts all of them back
- [ ] #3 Test: rename touching test/ and README.md, then restore, leaves both files byte-identical
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 dart analyze lib bin test reports No issues found
- [ ] #2 dart test passes
- [ ] #3 Checked with --dry-run where the rename pipeline changed
<!-- DOD:END -->
