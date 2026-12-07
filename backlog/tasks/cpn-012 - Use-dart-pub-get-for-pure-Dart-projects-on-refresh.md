---
id: CPN-012
title: Use dart pub get for pure Dart projects on refresh
status: To Do
assignee: []
created_date: '2026-12-07T19:46:00Z'
labels:
  - bug
dependencies: []
priority: medium
ordinal: 8000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
runPubGet always runs 'flutter clean' and 'flutter pub get', which fails on machines without Flutter and is wrong for a pure Dart package.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 Projects whose pubspec has no flutter sdk dependency run 'dart pub get' and skip clean
- [ ] #2 Flutter projects keep 'flutter clean' + 'flutter pub get'
- [ ] #3 Dry run names the command it would run
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 dart analyze lib bin test reports No issues found
- [ ] #2 dart test passes
- [ ] #3 Checked with --dry-run where the rename pipeline changed
<!-- DOD:END -->
