---
id: CPN-007
title: Fix Android package rename collisions and nested package moves
status: Done
assignee: []
created_date: '2026-12-07T19:46:00Z'
updated_date: '2026-12-08T16:54:00Z'
labels:
  - bug
dependencies: []
priority: high
ordinal: 3000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
updateAndroidPackageName uses plain replaceAll(old, new), so com.example.app also rewrites com.example.app2. When the new id is nested under the old one (com.example.app -> com.example.app.dev), _processSourceDirectory moves the old directory into its own subdirectory and crashes.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 Replacement only matches the old id as a whole identifier (not followed by [A-Za-z0-9_])
- [x] #2 Renaming to a child package (com.example.app -> com.example.app.dev) moves the sources and does not throw
- [x] #3 Tests cover the prefix case and the child-package case
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [x] #1 dart analyze lib bin test reports No issues found
- [x] #2 dart test passes
- [x] #3 Checked with --dry-run where the rename pipeline changed
<!-- DOD:END -->

## Final Summary

<!-- SECTION:FINAL_SUMMARY:BEGIN -->
Whole-id package replace, temp-folder move for child and parent packages, clash check that restores and throws. Commit a66c344.
<!-- SECTION:FINAL_SUMMARY:END -->
