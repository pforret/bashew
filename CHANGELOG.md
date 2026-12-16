![Changelog v1.0.0](https://img.shields.io/badge/CHANGELOG-v1.0.0-orange) 
# CHANGELOG
All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]
- put requirements/dependencies in separate file
- ADD: `Tool:pick` - pick one option from a list (lines on stdin) with fzf, gum or a bash menu, with optional "other: ..." free-text answer, default (used with -f or without terminal) and timeout
- ADD: `Os:has_tty` - check if there is a terminal to interact with
- ADD: `IO:fatal` - error message + stop with exit code 1, and `IO:stop` - message + stop without error (exit code 0)
- MOD: `IO:die` is now an alias of `IO:fatal` and stops with exit code **1** (was 0): scripts that used `IO:die` for a normal stop should use `IO:stop`
- MOD: the error trap keeps the real exit code (e.g. 3 for `exit 3`, 130 for Ctrl-C, 143 for TERM) and no longer shows "ERROR 0" after a plain `exit 0`
- FIX: `IO:fatal`/`IO:die` and `IO:alert` messages are also shown with `-Q`
- MOD: `bashew project` on an existing folder stops with exit code 1
- FIX: `bashew script` no longer overwrites an existing file (stops with an error, also with `-f`)
- FIX: `bashew init` also creates `.env.example`
- FIX: `bashew init` also removes `docs/`, `mkdocs.yml` and `CLAUDE.md`, and points `CONTRIBUTING.md` and `CODE_OF_CONDUCT.md` to the new repo and author
- MOD: README.md: one overview table, the 2 ways to get to `init` merged, usage block up to date, `new` alias documented

## [1.20.2] - 2023-04-22
### Added/changed
- MOD: README.md script.sh
- shellcheck warnings/cleanup bashew 

## [1.15.3] - 2021-04-11
### Added/changed
- detect unicode in testing
- check unicode support for ubuntu
- test CI 

## [1.13.8] - 2021-02-11
### Added/changed
- added features.md
- MOD: README.md 

## [1.13.6] - 2021-01-31
### Added/changed
- Update issue templates
- Merge branch 'master' of github.com:pforret/bashew
- ADD: CONTRIBUTING.md

## [1.1.0] - 2020-08-09
### Added/changed
- Implement 'bashew.sh script'
- Implement 'bashew.sh project'
- test basher install
- random script name generator
- fix bash_unit and shellcheck warnings

## [0.0.1] - 2020-08-06
### Added
- based on pforret/bash-boilerplate
- split customisation script and actual template script 
- support repos based on original template script
- support creating stand-alone scripts
