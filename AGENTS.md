# Agent instructions

## Project context

- Labadee is a Rails events API backed by MongoDB through Mongoid. Follow the
  existing controllers, serializers, and Minitest tests before adding patterns.
- Read [README.md](README.md) for setup and the supported v1 API contract.
  [config/application.rb](config/application.rb) defines the enabled frameworks.
  Controllers use `ActionController::API`; the session middleware is intentionally
  enabled for Devise. Do not remove it as incidental cleanup.
- Read versions from `Gemfile`, `Gemfile.lock`, `.ruby-version`, and the Docker
  files. [docs/upgrade/README.md](docs/upgrade/README.md) records historical
  checkpoints; its old versions and test results are not current requirements.

## Scope and authorization

- Inspect `git status` before editing. Preserve existing user changes and use a
  feature branch for project changes. Keep the diff focused on the requested task.
- Make routine implementation choices and perform reversible local work without
  repeatedly asking permission. Ask when a requirement is missing, a blocker
  needs user input, or the solution would materially expand the agreed scope.
- Commit, push, open/close/merge PRs, and deploy only when authorized for the
  current task. Honor authorization already given; do not ask for it again.
  If the task requests review first, stop at the agreed review point.
- For every change or feature, use small commits grouped by logical change or
  domain. Include relevant tests with implementation changes, keep unrelated
  concerns separate, and preserve this reviewable commit structure when preparing
  PRs.
- Avoid unrelated refactors, dependency upgrades, new infrastructure, or enabling
  SQL, storage, frontend, or job/cache services unless the task calls for them.

## Preserve these boundaries

- Preserve supported v1 routes, HTTP statuses, response fields, string IDs, and
  authentication behavior unless the task explicitly changes the API contract.
- Keep event ownership checks, event-scoped attendee lookups, scalar credential
  validation, and credential filtering. MongoDB driver logging must not expose
  credentials; see `config/initializers/mongoid.rb` and the logging tests.
- Use isolated test databases ending in `_test`. Never bypass the guards in
  `test/test_helper.rb`, point tests at development/production data, or remove
  existing database volumes without explicit authorization.
- Tests must use the existing geocoder stubs and mail delivery capture, without
  real geocoding requests or email delivery.
- Keep secrets out of commits, logs, PRs, and responses. Do not overwrite an
  existing `.env`; `bin/configure` intentionally refuses to replace it.
- Fix failures at their cause. Do not weaken assertions, disable security
  checks, suppress findings, or loosen authorization just to obtain a green run.

## Dependencies and runtime changes

- Make targeted dependency updates and regenerate the lockfile with the pinned
  Ruby and Bundler. Preserve its existing supported platforms and review any
  unrelated resolution changes.
- For a Ruby upgrade, align `.ruby-version`, `Gemfile`, the lockfile Ruby version,
  both stages of `Dockerfile`, `Dockerfile.upgrade`, `compose.upgrade.yml` defaults,
  and current README commands. Preserve historical upgrade records.
- Treat major dependency upgrades as compatibility work. Add required companion
  dependencies and verify behavior rather than accepting a version-only bump.
- Read the MongoDB/kernel compatibility comment before changing the CI runner
  pin in `.github/workflows/ci.yml`.

## Verification and handoff

- [.github/workflows/ci.yml](.github/workflows/ci.yml) is the verification source
  of truth. For application or dependency changes, rebuild and run its checks:

  ```sh
  docker compose build app
  docker compose run --rm app bin/check
  docker compose run --rm app bundle-audit check --update
  docker compose run --rm app brakeman --no-pager --exit-on-warn --exit-on-error
  ```

- Use a task-specific Compose project and the CI-only secret from the workflow;
  see the isolated recipe in [docs/agent-development.md](docs/agent-development.md).
  Stop that project's services afterward, without deleting existing volumes.
- Add a regression test for bug fixes or changed behavior. Documentation-only
  edits need link/command review and `git diff --check`, not an application build.
- Review the final diff for scope and accidental generated files. Report the
  behavior changed, checks passed/failed/not run, and any remaining blockers.
  Never report a check as passed when it was skipped or could not run.
- Write short PR descriptions explaining the problem, resulting behavior, and
  relevant validation. Keep task history and temporary plans out of this file.
