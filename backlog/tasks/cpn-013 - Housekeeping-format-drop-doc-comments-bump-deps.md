---
id: CPN-013
title: 'Housekeeping: format, drop doc comments, bump deps'
status: Done
assignee: []
created_date: '2026-12-07T19:46:00Z'
updated_date: '2026-12-08T20:39:00Z'
labels:
  - chore
dependencies: []
priority: low
ordinal: 9000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Six files are not dart-formatted, lib/src/utils.dart has /// doc comments against the project style, and yaml (3.1.4) and lints (6.1.0) have minor updates.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 dart format --set-exit-if-changed lib bin test exits 0
- [x] #2 No /// comments remain in lib/ or bin/
- [x] #3 yaml and lints on latest minor, pubspec.lock updated
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [x] #1 dart analyze lib bin test reports No issues found
- [x] #2 dart test passes
- [x] #3 Checked with --dry-run where the rename pipeline changed
<!-- DOD:END -->

## Final Summary

<!-- SECTION:FINAL_SUMMARY:BEGIN -->
dart format clean, no /// left, yaml ^3.1.4, lints ^6.1.0.
<!-- SECTION:FINAL_SUMMARY:END -->
