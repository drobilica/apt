# apt

The signed apt repository for pupinOS, built from release assets by GitHub Actions and served
by Pages at drobilica.com/apt. Never commit the private signing key; it is a GitHub secret.

## Checks

Before pushing: `bash -n build.sh upload.sh` (and `shellcheck build.sh upload.sh` if installed).
After pushing: confirm the `publish` workflow went green and `https://drobilica.com/apt/` lists
the expected packages.

## How changes are made

The same loop on every machine and in every pupin repo (pupinOS, pupinUI, pupinRF, megalink, apt):

1. **Change.** Small, focused commits. Keep code comments few and one line, only for what the
   code cannot say (a measured hardware fact, the reason for a workaround, `SAFETY:`). Longer
   explanations go in `docs/` or the commit message.
2. **Test.** Run the checks above; they must pass with no warnings.
3. **Device check** when the change touches hardware, boot, packaging or anything the user
   sees on the screen: deploy to the test device and confirm it works there. Stopping and
   starting apps on the test device needs no confirmation: it is a dev device.
4. **Independent review.** Before every push, a fresh subagent reviews the diff
   (`git diff $(git merge-base origin/main HEAD)`, which includes uncommitted work) for correctness bugs. Give it the diff and the goal, not your
   reasoning or conclusions. Fix what it finds that is real, and rerun the tests.
5. **Push.** When 2-4 pass, commit and push to `main` without asking, then report the commit
   hash and what changed. Do not push failing, unverified or experimental work.
   Network and git commands run under `timeout`.

Work happens on more than one computer. `git fetch` before starting and push finished work
promptly, so the other machine does not build on a stale tree.
