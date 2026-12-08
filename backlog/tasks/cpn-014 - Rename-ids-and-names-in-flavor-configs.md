---
id: CPN-014
title: Rename ids and names in flavor configs
status: To Do
assignee: []
created_date: '2026-12-07T19:53:00Z'
updated_date: '2026-12-08T18:44:00Z'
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
- [ ] #1 Every *.gradle and *.gradle.kts file directly under android/app gets the whole-id package rename
- [ ] #2 BUNDLE_NAME and BUNDLE_DISPLAY_NAME in ios/Flutter/*.xcconfig keep their flavor suffix and take the new app name as prefix
- [ ] #3 Tests cover a flavorizr.gradle.kts and a flavor xcconfig
- [ ] #4 Manifest @string labels and Info.plist $(...) values stay; Android app_name resValues in those Gradle files get the same flavor rename
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 dart analyze lib bin test reports No issues found
- [ ] #2 dart test passes
- [ ] #3 Checked with --dry-run where the rename pipeline changed
<!-- DOD:END -->
