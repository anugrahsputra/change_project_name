---
id: CPN-014
title: Rename ids and names in flavor configs
status: Done
assignee: []
created_date: '2026-12-07T19:53:00Z'
updated_date: '2026-12-08T20:37:00Z'
labels:
  - bug
dependencies:
  - CPN-007
priority: medium
ordinal: 10000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Flavored projects (flutter_flavorizr, as in use_me) keep per-flavor applicationIds in android/app/flavorizr.gradle.kts and iOS display names in ios/Flutter/*.xcconfig (BUNDLE_NAME, BUNDLE_DISPLAY_NAME). The tool only reads android/app/build.gradle(.kts) and Info.plist, so flavor ids and names keep the old values.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 Every *.gradle and *.gradle.kts file directly under android/app gets the whole-id package rename
- [x] #2 BUNDLE_NAME and BUNDLE_DISPLAY_NAME in ios/Flutter/*.xcconfig keep their flavor suffix and take the new app name as prefix
- [x] #3 Tests cover a flavorizr.gradle.kts and a flavor xcconfig
- [x] #4 Manifest @string labels and Info.plist $(...) values stay; Android app_name resValues in those Gradle files get the same flavor rename
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [x] #1 dart analyze lib bin test reports No issues found
- [x] #2 dart test passes
- [x] #3 Checked with --dry-run where the rename pipeline changed
<!-- DOD:END -->

## Final Summary

<!-- SECTION:FINAL_SUMMARY:BEGIN -->
Gradle files under android/app, renameFlavorNames for resValues and xcconfigs, references kept, warning for @string labels, backup covers flavor files. Checked on a use_me copy.
<!-- SECTION:FINAL_SUMMARY:END -->
