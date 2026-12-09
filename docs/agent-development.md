# Working with coding agents

Use a small set of project rules, a clear brief for each task, and executable
checks. The goal is to make the agent's work predictable and easy to review.

## Where instructions belong

| Location | Purpose |
| --- | --- |
| [AGENTS.md](../AGENTS.md) | Lasting project rules: architecture, API boundaries, data safety, verification, and authorization. |
| A task prompt or issue | The requested outcome, allowed scope, acceptance criteria, and permission to commit, publish, or merge. |
| [README.md](../README.md) | Setup instructions and the supported API contract for everyone working on the project. |
| [bin/check](../bin/check) and [CI](../.github/workflows/ci.yml) | Executable checks that establish whether a change works. |
| [Upgrade record](upgrade/README.md) | Historical decisions and tested checkpoints. |

Codex discovers `AGENTS.md` as project guidance. This guide is a repository
convention linked from that file, not another automatically loaded instruction
filename. Other agents may require a different entry point; check their discovery
rules and point that entry point to `AGENTS.md` instead of maintaining copies.
See [OpenAI's instruction discovery guide](https://learn.chatgpt.com/docs/agent-configuration/agents-md).

One root instruction file is enough for this repository today. Add a nested
`AGENTS.md` only when a directory needs different rules. Add a focused skill under
`.agents/skills/<name>/SKILL.md` when a repeated workflow needs its own procedure
or scripts, such as a recurring dependency upgrade. Avoid creating empty folders
or a separate instruction file for every possible agent role.
See [OpenAI's skills guide](https://learn.chatgpt.com/docs/build-skills).

## Give each task a clear brief

Describe what success means and the boundaries that matter. Let the agent choose
routine implementation details. For example:

```text
Goal: Upgrade <gem> to <version> and resolve any compatibility failures.
Scope: Gemfile, Gemfile.lock, and tests directly affected by the upgrade.
Constraints: Preserve v1 API behavior, Ruby version, and locked platforms.
Acceptance: CI's tests, application checks, dependency audit, and Brakeman pass.
Delivery: Work on a new branch. Show the diff and results; leave it uncommitted.
```

When ready to publish, give that authority explicitly:

```text
Commit the reviewed changes, push the branch, and open a PR against main.
Leave merging to me.
```

Alternatively, explicitly authorize merging after the required checks pass.
Authorization for one task does not become standing permission for future tasks.
Keep review points explicit so phrases such as "go ahead" have a clear scope.

For small fixes, a brief and the existing tests are usually enough. For changes
across several components, have the agent outline the approach and verification
before editing. For work spanning sessions, save a short plan in
`docs/plans/<task>.md` when needed, with decisions, completed steps, and remaining
checks. A plan is working context, not a second set of project rules.

## Run checks without touching existing development data

Use Docker rather than assuming the host Ruby matches the lockfile. From the
repository root, use a unique Compose project name for each task. This example
uses the same non-deployment secret as CI and a separate named MongoDB volume:

```sh
export COMPOSE_PROJECT_NAME=labadee-agent-example
export SECRET_KEY_BASE=ci-only-isolated-test-environment-secret-key-base-not-used-for-deployment

docker compose build app
docker compose run --rm app bin/check
docker compose run --rm app bundle-audit check --update
docker compose run --rm app brakeman --no-pager --exit-on-warn --exit-on-error

docker compose down
```

Replace the example project name before use. `bin/check` runs Minitest, Zeitwerk,
and a production configuration/MongoDB connection check against the isolated
test database. Check each command's exit status; clean up even when a check
fails. Keep the workflow authoritative if its commands or environment change.

For behavior changes, add or update a test that would catch the reported problem.
For documentation-only changes, review links and commands and run
`git diff --check`. Avoid adding tests that only repeat the implementation.

## Make rules enforceable

Instruction files guide decisions; they do not enforce permissions. Keep the
database guards and regression tests in code. Use agent sandbox/approval settings
to control access, and required CI checks on `main` to enforce merge requirements.
Repository instructions are not a reason to grant production access or weaken
those controls. Configuring GitHub branch protection is a separate setup step.

Review a change's behavior and final diff, as well as its green checks. A useful
handoff states what changed, why, which checks ran, and anything still unverified.

## Keep the guidance useful

Update `AGENTS.md` when architecture changes or recurring review feedback exposes
a missing rule. Prefer a concrete instruction with a reason over slogans such as
"write clean code." Link to existing scripts and documentation instead of copying
their full contents. Keep current task progress, old CI counts, and pinned version
numbers in their proper sources so the instructions do not drift.

After adopting or changing project instructions, start a fresh agent session in
this checkout and ask which instruction files it loaded. This checks discovery
without asking the agent to edit files or publish anything.
