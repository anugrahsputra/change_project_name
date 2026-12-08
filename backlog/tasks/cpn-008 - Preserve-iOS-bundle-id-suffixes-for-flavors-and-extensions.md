---
id: CPN-008
title: Preserve iOS bundle id suffixes for flavors and extensions
status: Done
assignee: []
created_date: '2026-12-07T19:46:00Z'
updated_date: '2026-12-08T17:07:00Z'
labels:
  - bug
dependencies: []
priority: high
ordinal: 4000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
updateIOSBundleId sets every PRODUCT_BUNDLE_IDENTIFIER in project.pbxproj to one value, keeping only a .RunnerTests suffix. Flavor builds (com.x.app.dev) and app extensions (com.x.app.widget) all collapse onto the same id. The dry run also reports a change when the id is unchanged.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 Each PRODUCT_BUNDLE_IDENTIFIER that starts with the old base id keeps its suffix and gets the new base
- [x] #2 No write and no 'would change' line when the bundle id is unchanged
- [x] #3 Tests cover a flavor suffix and an extension suffix
- [x] #4 Values with build-setting variables ($(...)) are left alone; every base id (a value no other value extends) moves to the new id
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [x] #1 dart analyze lib bin test reports No issues found
- [x] #2 dart test passes
- [x] #3 Checked with --dry-run where the rename pipeline changed
<!-- DOD:END -->

## Final Summary

<!-- SECTION:FINAL_SUMMARY:BEGIN -->
rewriteBundleIds keeps suffixes, handles several bases and orphan RunnerTests ids, skips $(...) values. Quiet dry run when unchanged.
<!-- SECTION:FINAL_SUMMARY:END -->
