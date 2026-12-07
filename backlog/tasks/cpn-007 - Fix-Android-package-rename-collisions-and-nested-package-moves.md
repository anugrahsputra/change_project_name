---
id: CPN-007
title: Fix Android package rename collisions and nested package moves
status: To Do
assignee: []
created_date: '2026-12-07T19:46:00Z'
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
- [ ] #1 Replacement only matches the old id as a whole identifier (not followed by [A-Za-z0-9_])
- [ ] #2 Renaming to a child package (com.example.app -> com.example.app.dev) moves the sources and does not throw
- [ ] #3 Tests cover the prefix case and the child-package case
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 dart analyze lib bin test reports No issues found
- [ ] #2 dart test passes
- [ ] #3 Checked with --dry-run where the rename pipeline changed
<!-- DOD:END -->
