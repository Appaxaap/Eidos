# Eidos — Git Workflow Rules

These rules apply to the whole project. Git history must stay clean, meaningful and logically organized.

## 0. No co-author tags, no Claude mentions

- Never add a `Co-Authored-By:` line for Claude or any other AI tool.
- Never mention Claude or Claude Code in a commit message or pull request, including "Generated with" lines.
- This overrides any tool's default attribution.

## 1. Commit every completed change

Every completed logical change is committed. Do not leave finished work uncommitted, and do not wait until the end of a large task to make one giant commit.

```text
make the change → test it → review the diff → commit → push
```

## 2. One logical change = one commit

```text
fix: close the app menu when clicking outside
```

Do not split one small change across several unnecessary commits.

## 3. Independent changes = separate commits

Changes made in the same session do not automatically belong together.

Do this:

```text
fix: correct login redirect
style: redesign dashboard
perf: speed up database queries
```

Not this:

```text
fix login, redesign dashboard and optimize database
```

## 4. What counts as a separate change

Changes with different purposes, or that can stand on their own: new feature, bug fix, UI/design change, refactoring, database change, authentication change, API change, performance work, configuration, dependency update, documentation, tests, build/deployment.

When in doubt, split.

## 5. Do not mix unrelated changes

A commit such as `feat: add emoji picker` must not also contain unrelated formatting, dependency updates, bug fixes, documentation or UI changes. Each commit has one clear purpose.

## 6. Review before committing

1. Check `git status`.
2. Review the diff.
3. Identify all modified, added and deleted files.
4. Make sure unrelated files are not included.
5. Verify the change works.
6. Run relevant tests and checks.
7. Check for build or type errors where applicable.
8. Remove accidental changes.
9. Stage only the files belonging to this change.
10. Commit.

Do not blindly run `git add .` or `git add -A` when the working tree holds several unrelated changes. Stage intentionally (`git add <file>`, or `git add -p` for parts of a file).

## 7. Commit message format

Use Conventional Commit prefixes:

```text
feat:      new feature
fix:       bug fix
style:     UI or design change
refactor:  restructuring without behaviour change
perf:      performance
docs:      documentation
test:      tests
build:     build, install or deployment
chore:     configuration, dependencies, upkeep
```

Examples:

```text
feat: add player hover card
fix: reattach panels after sleep
docs: add git workflow rules
```

The message describes what changed. Avoid `update`, `fix`, `changes`, `stuff`, `wip` or `final`.

## 8. No giant commits

A single `update everything` commit holding authentication, UI, database, API, bug fixes and dependencies is wrong. Split it:

```text
feat: add session refresh
style: redesign settings page
feat: add database migration
fix: handle empty API response
chore: update dependencies
```

## 9. Commit order matters

When changes depend on each other, commit the foundation first:

```text
feat: add saved preferences
feat: add settings window
docs: describe settings
```

## 10. Push rule

Push completed commits to the configured remote. Do not leave them unpushed without a specific reason.

```text
one change:       change → commit → push
several changes:  change A → commit A → push, change B → commit B → push
```

## 11. Do not squash independent changes

Keep these separate:

```text
fix: correct clock alignment
feat: add power menu
```

Do not replace them with:

```text
update shell
```

## 12. Existing uncommitted changes

Check the Git state before starting a task. If there are uncommitted changes already:

- Do not overwrite them.
- Do not discard them.
- Do not include them in your commit automatically.
- Work out which changes belong to the current task, and keep the rest separate.

Stage only the files or hunks of the current task. Protect existing work.

## 13. Never destroy work

No destructive Git commands unless clearly required and authorized, for example:

```bash
git reset --hard
git clean -fd
git checkout -- .
git restore .
git push --force
```

Never discard, overwrite or reset uncommitted changes just to make the repository clean.

## 14. Before pushing

1. Confirm the branch.
2. Review the commits being pushed.
3. Confirm there are no accidental files.
4. Confirm the implementation works.
5. Run relevant tests and checks.
6. Confirm the commit messages are meaningful.
7. Push to the configured remote.

Do not push broken or accidental work.

## 15. Final principle

Every commit answers: **"What single logical change does this commit represent?"** If the answer contains "and", consider splitting it.

```text
clean history = one purpose per commit, in an order that tells the project's story
```

From now on:

- Commit completed logical changes.
- Keep independent changes in separate commits.
- Never mix unrelated work.
- Use meaningful commit messages.
- Review diffs before committing.
- Protect existing uncommitted work.
- Avoid destructive Git operations.
- Push completed commits to the configured remote.
- Keep the Git history clean and understandable.
- No Claude co-author tags or mentions.
