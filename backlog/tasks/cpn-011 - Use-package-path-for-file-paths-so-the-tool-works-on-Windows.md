---
id: CPN-011
title: 'Use package:path for file paths so the tool works on Windows'
status: To Do
assignee: []
created_date: '2026-12-07T19:46:00Z'
updated_date: '2026-12-08T18:44:00Z'
labels:
  - bug
dependencies: []
priority: medium
ordinal: 7000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Paths are built with hardcoded '/' and filtered with substring checks like contains('build/'). That breaks on Windows and also skips folders such as lib/rebuild/. package:path is already a dependency but unused. Process.start('flutter') on Windows needs runInShell.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 lib/rebuild/foo.dart is found by findDartFiles
- [ ] #2 flutter/dart processes start with runInShell on Windows
- [ ] #3 Exclusion checks and file-name cuts use package:path; excluded dirs match whole path segments
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 dart analyze lib bin test reports No issues found
- [ ] #2 dart test passes
- [ ] #3 Checked with --dry-run where the rename pipeline changed
<!-- DOD:END -->
