---
id: CPN-010
title: Make backup and restore cover every file the rename writes
status: Done
assignee: []
created_date: '2026-12-07T19:46:00Z'
updated_date: '2026-12-08T17:14:00Z'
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
- [x] #1 Backup includes every Dart file the imports step can touch, plus README.md and CHANGELOG.md when present
- [x] #2 restoreBackup puts all of them back
- [x] #3 Test: rename touching test/ and README.md, then restore, leaves both files byte-identical
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [x] #1 dart analyze lib bin test reports No issues found
- [x] #2 dart test passes
- [x] #3 Checked with --dry-run where the rename pipeline changed
<!-- DOD:END -->

## Final Summary

<!-- SECTION:FINAL_SUMMARY:BEGIN -->
Backup by relative path: fixed file list, all Dart files, android/app/src. Restore mirrors it.
<!-- SECTION:FINAL_SUMMARY:END -->
