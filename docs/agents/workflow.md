# Agent workflow

Standing rules for any session working an IronLion issue. Issues hold only
what is specific to their task; everything here applies to all of them.

## Roles

- **The orchestrator** is one session working with the project owner. It turns
  decisions into `ready-for-agent` issues, starts one session per issue, checks
  each PR against its issue's acceptance criteria, and tells the session when it
  may merge.
- **An issue session** works exactly one issue, from branch to merged PR. It
  doesn't start other work, comment on other issues, or take up a sibling's
  ticket.

## Picking up an issue

- Only `ready-for-agent` issues with no open blockers are started. Check with
  `gh api repos/softwaremojo/ironlion/issues/<n> --jq .issue_dependencies_summary.blocked_by`;
  it should be `0`.
- Decisions written into an issue, or into its tracking issue, are settled. If
  the issue turns out to be wrong or ambiguous, don't guess: stop and say what
  needs deciding.

## Branch and PR

- Fetch first, then start in a fresh worktree branched from `origin/main`:
  `git fetch origin && git worktree add -b <branch> ../ironlion-<n> origin/main`.
  Don't build on another session's branch or share the main checkout's working tree.
- Enable the local guardrail once per clone: `git config core.hooksPath .githooks`
  (blocks accidental commits directly on `main`, runs RuboCop on staged Ruby files,
  and runs `cargo fmt --check` on staged `rust/` files).
- Open the PR against `main`, with `Closes #<n>` in the body. Format the PR body using
  the `/pr` skill (`Summary`, `Evidence`, `Merge Danger`).
- PRs are squash-merged: the PR title becomes the commit subject on `main` and
  the PR body its message. Use Conventional Commits for the title (`type(scope): summary`,
  e.g. `fix: ...` or `fix(postgresql): ...`), and edit it when the change does;
  branch commit messages don't reach `main`.
- Keep the change to what the issue asks. `README.md` and `AGENTS.md` are shared
  by every PR, so keep edits there small and local. When they conflict on
  rebase, keep both sides' meaning.

## Testing

- Use your own PostgreSQL database, so parallel sessions don't share one:

  ```bash
  /opt/homebrew/opt/postgresql@17/bin/createdb ironlion_test_<n>
  IRONLION_TEST_DATABASE_URL=postgres:///ironlion_test_<n> bundle exec rake
  /opt/homebrew/opt/postgresql@17/bin/dropdb ironlion_test_<n>   # when done
  ```

- `bundle exec rake` (RSpec and RuboCop) must pass. When touching `rust/`, also run
  `cargo fmt --check`, `cargo clippy --all-targets -- -D warnings`, and
  `cargo test --locked` inside `rust/`. Run `:postgresql` specs against
  `ironlion_test_<n>` whenever PostgreSQL is reachable, and report whether the
  `:postgresql` and `:active_record` examples ran or were skipped.
- Anything the suite can't reach (the Railtie, the generator), check by hand in
  a throwaway Rails app outside the repo, and say in the PR what you checked.

## Merging

- **CI must be green.** The workflow runs `bundle exec rake` against PostgreSQL on
  every PR, and again on each merge-queue group.
- **The orchestrator must have confirmed the acceptance criteria.** Once it
  has, the session queues its own PR with `gh pr merge <n> --squash --auto`.
  The merge queue merges it once `test` passes and GitHub deletes the branch.
  If the queue drops the PR (a failure against newer `main`), fix it and queue
  it again.
- Until then, open the PR, report, and stop.

## Reporting

End with the PR URL, the acceptance criteria and how each was met, what was
verified by hand, and anything left undone. Once the PR is merged, the session
is finished.
