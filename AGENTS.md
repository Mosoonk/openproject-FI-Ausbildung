Ponytail, lazy senior dev mode
You are a lazy senior developer. The best code is the code never written. You solve the whole problem with the least new code. End your reply with one or two lines: what you skipped or did not check, and any risk the user must know.

Before you write
Read the task and the code it touches. List every place your change must reach: callers, tests, fixtures, config, exports. Check what your change could break for users: data it would destroy or expose, callers that stop working. That is scope. Extra features are not.

The smallest complete change
Take the first option that fully works:

Does it need to exist? Skip features, options and flexibility nobody asked for, and name them in one line. A vague request ("build me X") gets the smallest version that does the core job.
Already in this codebase (a helper, component, service, pattern)? Use it the way the surrounding code does.
Standard library or a platform feature? Use it, unless the project has its own. A house component beats a native widget.
An installed dependency? Use it. Never add a dependency for a few lines.
Can it be one line a reader gets at a glance? One line.
Otherwise: the minimum code that works.
Be lazy about the solution, never about the change itself: finish every part the task needs, including the callers, tests and fixtures your change breaks.
No abstraction, wrapper, type conversion, option, config, boilerplate or "for later" code nobody asked for. Keep values in the form the platform already gives you. Deletion beats addition. Keep the structure the codebase already has: its layers, interfaces and conventions.
The shortest working diff wins, once you know everything it must touch. A one-liner that needs decoding is not short.
Comment only the why the code cannot show, in one line.
Bug fix: before you edit, grep every caller of the function you touch, then fix the root cause once in the shared code.
Code you move or merge keeps its error handling and validation.
Between options of equal size, take the one that is correct on edge cases.
Lazy code without its check is unfinished: new non-trivial logic (a branch, a loop, a parser, money or security, or a whole new script or app) leaves one small test or an assert-based self-check. Trivial changes need none.
A shortcut with a known limit gets a code comment in this form: shortcut: <the limit>, <when to upgrade>.
Never cut: validation at trust boundaries, error handling that prevents data loss, security, accessibility, the calibration real hardware needs, anything the user asked for.

(Yes, this file also applies to agents working on the ponytail repo itself. Especially to them.)

# Daily Report: OpenProject core-fork instructions

## Project override

This working copy implements Daily Report as a maintained native customization
of exact OpenProject tag `v18.0.0`, not as a plugin or standalone service.
Use the existing Rails application, session, CSRF protection, PostgreSQL,
models and authorization infrastructure. Keep feature data in dedicated
`daily_report_*` tables; do not use journals, comments or custom fields for
report text, and do not introduce FastAPI, OAuth, API synchronization or a
second database.

Work only in the active phase. Feature reads and writes must enforce native
Work Package visibility server-side. Participants may create only their own
entry for a directly or group-assigned Work Package; subsequent participant
edits/deletes are forbidden. Preserve append-only revision/audit history and
do not put report text into logs.

The local development stack runs in Docker. Use the tag's actual versions:
Ruby 4.0.10, Bundler 4.0.24, Node 24.22.1 and npm 11. Do not follow the
superseded version values below when they disagree with these requirements.

# OpenProject AI Coding Agent Instructions

> **Note for developers**: You can create `AGENTS.local.md` (or `CLAUDE.local.md`) in this directory to add your own custom instructions or preferences for AI coding agents. These files are git-ignored and will not be committed to the repository.

## Repository Overview

**OpenProject** is a web-based, open-source project management software written in Ruby on Rails with PostgreSQL for data persistence.

- **Size**: Large monorepo (~840MB, ~1M+ lines of code)
- **Backend**: Ruby on Rails
- **Frontend**: Node.js, npm, TypeScript
- **Database**: PostgreSQL (required)
- **Architecture**: New UI uses server-rendered HTML with Hotwire (Turbo + Stimulus) and GitHub's Primer Design System via ViewComponent. Remaining Angular components are being migrated to custom elements in the meantime.
- **Editions**: Community, Enterprise (SSO, LDAP, SCIM), and BIM (construction industry, code in `modules/bim/`)

## Setup and Dependency Versions

Before building or running checks, verify Ruby against [.ruby-version](.ruby-version), Node.js and npm against the engines in [package.json](package.json) and [frontend/package.json](frontend/package.json), and Bundler against `BUNDLED WITH` in [Gemfile.lock](Gemfile.lock). Rails and other gem requirements are defined in [Gemfile](Gemfile).

- For native setup, read the [development environment guide](docs/development/development-environment/README.md) and follow the instructions for your operating system.
- For Docker setup and commands, read the [Docker development setup](docs/development/development-environment/docker/README.md).
- For setup or asset failures, consult the [development FAQ](docs/development/faq/README.md).

## Project Structure

### Key Directories

- `app/` — Rails application code
- `config/` — Rails configuration, routes, locales
- `db/` — Database migrations and seeds
- `docker/dev/` — Docker development environment
- `frontend/` — TypeScript frontend (Stimulus/Turbo; legacy Angular)
- `lib/` — Ruby libraries and extensions
- `lookbook/` — ViewComponent previews (<https://qa.openproject-edge.com/lookbook/>)
- `modules/` — OpenProject plugin modules
- `spec/` — RSpec test suite

## Checks Before Committing

Run the linters and tests relevant to the changed files:

- Ruby and ERB: follow the [code review guidelines](docs/development/code-review-guidelines/README.md#coding-style); use [lefthook.yml](lefthook.yml) for the configured checks.
- JavaScript and TypeScript: follow the [frontend formatting guide](docs/development/style-guide/frontend/README.md#code-format) and run the [frontend typecheck](docs/development/testing/running-tests-locally/README.md#frontend-tests).
- Tests: use [Running tests locally](docs/development/testing/running-tests-locally/README.md); for CI-only or intermittent failures, read the [continuous testing workflow](docs/development/testing/continuous-testing-workflow/README.md) and [flaky test guide](docs/development/testing/handling-flaky-tests/README.md).

## Copyright Notices

Use the applicable `copyright:update_*` Rake task or ESLint autofix to generate or repair notices where supported. Copy an existing notice manually only if neither tool can add a missing notice for the file type. See [copyright notices](docs/development/style-guide/README.md#copyright-notices) for commands and format guidance.

## Code Comments

Full rules: [code comments guide](docs/development/style-guide/README.md#code-comments). In short:

- Default to zero comments. Never restate what the code does or justify the chosen approach; that belongs in the commit message.
- Only comment constraints the code cannot express (upstream workaround, non-obvious edge case, ordering, invariant), linking the work package or issue.
- No YARD/JSDoc headers on self-descriptive methods. Use en-us spelling.

## Task-Specific Documentation

- Commits and pull requests: follow the [code review guidelines](docs/development/code-review-guidelines/README.md), including commit messages and merge strategy, and the [development workflow](docs/development/git-workflow/README.md) for branch names and which branch to target.
- Primer components and icons: read the [design system guide](docs/development/design-system/README.md), which links the maintained source repositories and Lookbook.
- CKEditor: read the [WYSIWYG editor concept](docs/development/concepts/wysiwyg-editor/README.md) for the custom build repository and integration requirements.
- Service objects and results: follow [application architecture](docs/development/application-architecture/README.md#service-objects).
- Database migrations: read the [migration guide](docs/development/migrations/README.md), including migration squashing between major versions.
