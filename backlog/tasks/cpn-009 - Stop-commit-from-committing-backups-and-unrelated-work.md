---
id: CPN-009
title: Stop --commit from committing backups and unrelated work
status: Done
assignee: []
created_date: '2026-12-07T19:46:00Z'
updated_date: '2026-12-08T17:11:00Z'
labels:
  - bug
dependencies: []
priority: high
ordinal: 5000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
createGitCommit runs 'git add .', which stages the .cpn_backup_* folder and any work the user had not committed before running the tool.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 The .cpn_backup_* folder is never staged
- [x] #2 If the working tree was dirty before the rename, the commit is skipped with a warning that says why
- [x] #3 Tests cover both cases in a temp git repo
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [x] #1 dart analyze lib bin test reports No issues found
- [x] #2 dart test passes
- [x] #3 Checked with --dry-run where the rename pipeline changed
<!-- DOD:END -->

## Final Summary

<!-- SECTION:FINAL_SUMMARY:BEGIN -->
git add excludes backups; isWorkingTreeClean gates the commit, ignoring old backups and honoring untracked files.
<!-- SECTION:FINAL_SUMMARY:END -->
