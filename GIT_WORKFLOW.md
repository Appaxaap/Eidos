# PROJECT — GIT WORKFLOW RULES

From this point forward, follow these Git workflow rules throughout the entire project.

Git history must remain clean, meaningful, and logically organized.

---

## 0. NO CLAUDE ATTRIBUTION

- Never add a `Co-Authored-By:` line for Claude or any other AI tool.
- Never mention Claude or Claude Code in a commit message or pull request, including "Generated with" lines.
- This overrides any tool's default attribution.

## 1. COMMIT EVERY COMPLETED CHANGE

Every completed logical change must be committed.

Do not leave completed work sitting as uncommitted changes unnecessarily.

The workflow should be:

```text
Implement
   ↓
Verify
   ↓
Review changes
   ↓
Identify logical changes
   ↓
Create separate commits
   ↓
Push when authorized
```

Do not wait until the end of a large task to create one giant commit.

## 2. ONE LOGICAL CHANGE = ONE COMMIT

If a task results in ONE logical change, create ONE commit for it.

Example:

```text
feat: add user profile management
```

Do not split one small logical change across multiple unnecessary commits.

## 3. INDEPENDENT CHANGES = SEPARATE COMMITS

If multiple independent changes are made during the same working session, they MUST be committed separately.

For example, if the work contains:

1. Login redirect bug fix
2. Dashboard UI redesign
3. Database optimization

Create:

```text
fix: correct login redirect
feat: redesign dashboard interface
perf: optimize database queries
```

Do NOT create:

```text
feat: improve application
```

The fact that changes were made during the same session does NOT mean they belong in the same commit.

## 4. WHAT COUNTS AS A SEPARATE LOGICAL CHANGE?

Treat changes as separate commits when they have different purposes or can reasonably stand on their own.

Examples:

- New feature
- Bug fix
- UI/design change
- Refactoring
- Database change
- Authentication change
- API change
- Performance optimization
- Configuration change
- Dependency update
- Documentation update
- Test changes
- Build/deployment changes

When in doubt, prefer logically separated commits rather than one oversized commit.

## 5. DO NOT MIX UNRELATED CHANGES

Do not include unrelated modifications in the same commit.

For example:

```text
fix: correct login redirect
```

should not also contain:

- Unrelated formatting changes
- Unrelated dependency updates
- Unrelated bug fixes
- Unrelated documentation changes
- Unrelated UI changes

Each commit should represent one clear purpose.

## 6. REVIEW CHANGES BEFORE COMMITTING

Before every commit:

1. Check Git status.
2. Review the diff.
3. Identify all modified, added, and deleted files.
4. Make sure unrelated files are not included.
5. Verify the change works.
6. Run relevant tests and checks.
7. Check for build or type errors where applicable.
8. Remove accidental changes only with appropriate authorization.
9. Stage only the files belonging to that logical change.
10. Create the commit.

Do not blindly commit everything with:

```bash
git add .
git commit -m "update"
```

when the working tree contains multiple unrelated changes.

Stage changes intentionally when necessary.

## 7. COMMIT MESSAGE FORMAT

Use clear Conventional Commit-style messages.

Preferred prefixes:

```text
feat:     New feature
fix:      Bug fix
refactor: Code restructuring without behavior changes
perf:     Performance improvement
docs:     Documentation changes
test:     Test changes
style:    Formatting or styling changes
build:    Build system or dependency changes
ci:       CI/CD changes
chore:    Maintenance tasks
```

Examples:

```text
feat: add password reset functionality
fix: resolve authentication redirect issue
refactor: simplify database repository layer
perf: optimize dashboard data loading
docs: update API integration guide
test: add coverage for payment validation
build: update Flutter dependencies
```

Commit messages must describe WHAT changed.

Avoid meaningless messages such as:

```text
update
changes
fixes
final
latest
miscellaneous
```

## 8. DO NOT USE GIANT COMMITS

Avoid large commits containing many unrelated changes.

Bad:

```text
feat: application improvements
```

containing:

- Authentication changes
- UI redesign
- Database migration
- API changes
- Bug fixes
- Dependency updates

Instead, separate them into meaningful commits.

Good:

```text
fix: resolve authentication redirect
feat: redesign dashboard interface
feat: add payment history API
perf: optimize database queries
build: update application dependencies
```

## 9. COMMIT ORDER MATTERS

When multiple logical changes depend on each other, commit them in a sensible order.

Example:

```text
1. feat: add database schema for notifications
2. feat: implement notification API
3. feat: add notification interface
4. test: add notification integration tests
5. docs: document notification functionality
```

Keep the history understandable from beginning to end.

## 10. PUSH RULE

After completing and committing the required changes, push them to the configured remote when authorized.

For a single logical change:

```bash
git push origin <branch-name>
```

For multiple independent changes, push the completed commits together after reviewing the full push scope.

Do not leave completed commits unpushed without a specific reason.

**Important:** Never push without explicit authorization when pushing can trigger a production deployment or other consequential external action.

## 11. DO NOT SQUASH INDEPENDENT CHANGES

Do not combine independent changes into one commit merely for convenience.

For example, these should remain separate:

```text
fix: resolve login redirect
feat: redesign dashboard
perf: optimize database queries
```

Do not replace them with:

```text
feat: improve application
```

The Git history should preserve the actual logical development of the project.

## 12. EXISTING UNCOMMITTED CHANGES

Before starting a task, check the current Git state.

If the repository already contains uncommitted changes:

- Do NOT automatically overwrite them.
- Do NOT automatically discard them.
- Do NOT automatically include them in your commit.
- Determine which changes belong to the current task.
- Keep unrelated existing work separate.

If necessary, stage only the files or individual hunks belonging to the current task.

Protect existing user work.

## 13. NEVER DESTROY USER WORK

Never use destructive Git commands unless explicitly required and clearly authorized.

Avoid commands such as:

```bash
git reset --hard
git clean -fd
git checkout -- .
git restore .
git stash drop
git branch -D <branch-name>
```

These commands can remove existing work or data.

Never discard, overwrite, or reset uncommitted user changes simply to make the repository clean.

## 14. BEFORE PUSHING

Before pushing:

1. Confirm the correct branch.
2. Review the commits being pushed.
3. Confirm there are no accidental files.
4. Confirm the working implementation is valid.
5. Run relevant tests and checks.
6. Confirm commit messages are meaningful.
7. Check whether pushing triggers deployment.
8. Obtain explicit approval when required.
9. Push to the configured remote.

Do not push broken or accidental work.

## 15. FINAL GIT PRINCIPLE

The Git history should tell the story of the project clearly.

Every commit should answer:

"What single logical change does this commit represent?"

If the answer contains "and", consider whether the work should be split into multiple commits.

The goal is:

```text
Clean history
Meaningful commits
Independent changes separated
Completed work committed
No accidental modifications
No lost user work
Controlled pushes
```

From now on:

- Commit completed logical changes.
- Keep independent changes in separate commits.
- Never mix unrelated work.
- Use meaningful commit messages.
- Review diffs before committing.
- Protect existing uncommitted work.
- Avoid destructive Git operations.
- Push completed commits when authorized.
- Keep the Git history clean and understandable.
- No Claude co-author tags or mentions.

These rules apply throughout the project unless I explicitly authorize an exception.
