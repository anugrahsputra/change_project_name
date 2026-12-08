# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [2.2.0] - 2026-12-09

### Fixed

- Rename only the exact package in imports and the pubspec name
- Rename whole Android package ids and move nested packages safely
- Keep iOS bundle id suffixes for flavors, extensions and tests
- Keep backups and unrelated work out of --commit
- Back up and restore every file the rename writes
- Match excluded folders by name and handle Windows paths
- Run dart pub get for pure Dart projects on refresh
- Rename ids and app names in flavor configs

### Changed

- Format, drop doc comments, bump yaml and lints

## [2.1.0] - 2026-07-08

### Added

- Add --version, auto-restore on failure, bundle-id fixes


### Changed

- Refactor git-cliff configuration and regenerate CHANGELOG.md

## [2.0.0] - 2026-03-06

### Added

- Implement interactive wizard, backups, configuration-driven renaming, and bump version to 2.0.0


### Changed

- Remove duplicate tag_pattern in cliff.toml


### Dependencies

- Change publisher

- Change publis_to url

- Remove publish_to


### Documentation

- Add backlogs config

- Update README.md and add advanced usage guide for version 2.0.0

## [1.1.0] - 2025-12-27

### Added

- Major refactor, modularization, and version bump to 1.1.0

## [1.0.7] - 2025-12-03

### Changed

- Bump version to 1.0.7

- Update publisher to publish_to


### Documentation

- Update changelog

- Update changelog for v1.0.7

- Update changelog with cliff-generated content


### Fixed

- Correct newline character and package name validation logic

- Publisher url

- Change publisher

## [1.0.6] - 2025-10-20

### Changed

- Add publisher


### Documentation

- Update README

## [1.0.5] - 2025-10-05

### Changed

- Bump version


### Documentation

- Update CHANGELOG

- Update README

## [1.0.4] - 2025-10-04

### Changed

- Bump version to 1.0.4


### Documentation

- Update cliff.toml'

## [1.0.3] - 2025-09-28

### Changed

- Update CHANGELOG for version 1.0.2 and enhance documentation

- Update version to 1.0.3 and enhance CHANGELOG with documentation improvements


### Documentation

- Add initial CHANGELOG.md for tracking changes

## [1.0.2] - 2025-09-21

### Added

- Add flutter project example


### Changed

- Enhance documentation and improve argument parsing in CLI tool

- Update version to 1.0.2 and enhance CHANGELOG with new features and removals


### Documentation

- Enhance changelog format and add cliff.toml configuration

## [1.0.1] - 2025-09-06

### Changed

- Remove unnecessary code

- Bump version


### Documentation

- Update documentation

- Update

[2.1.0]: https://github.com/anugrahsputra/change_project_name/compare/v2.0.0...v2.1.0
[2.0.0]: https://github.com/anugrahsputra/change_project_name/compare/v1.1.0...v2.0.0
[1.1.0]: https://github.com/anugrahsputra/change_project_name/compare/v1.0.7...v1.1.0
[1.0.7]: https://github.com/anugrahsputra/change_project_name/compare/v1.0.6...v1.0.7
[1.0.6]: https://github.com/anugrahsputra/change_project_name/compare/v1.0.5...v1.0.6
[1.0.5]: https://github.com/anugrahsputra/change_project_name/compare/v1.0.4...v1.0.5
[1.0.4]: https://github.com/anugrahsputra/change_project_name/compare/v1.0.3...v1.0.4
[1.0.3]: https://github.com/anugrahsputra/change_project_name/compare/v1.0.2...v1.0.3
[1.0.2]: https://github.com/anugrahsputra/change_project_name/compare/v1.0.1...v1.0.2

