---
id: CPN-006
title: Anchor package import rewrite to the exact package name
status: Done
assignee: []
created_date: '2026-12-07T19:46:00Z'
updated_date: '2026-12-07T21:04:00Z'
labels:
  - bug
dependencies: []
priority: high
ordinal: 2000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
_updateImports replaces 'package:<old>' with no trailing slash, so renaming 'app' also rewrites imports of 'package:app_utils/...'. The pubspec step uses replaceFirst('name: <old>'), which misses quoted names like name: "app" and can match a prefix.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 Only 'package:<old>/' imports are rewritten; 'package:<old>_x/' imports stay untouched
- [x] #2 pubspec top-level name is rewritten when written plain or quoted, and nothing else in pubspec changes
- [x] #3 A test covers each case
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 dart analyze lib bin test reports No issues found
- [ ] #2 dart test passes
- [ ] #3 Checked with --dry-run where the rename pipeline changed
<!-- DOD:END -->
