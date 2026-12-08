# apt

The signed apt repository for pupinOS, built from release assets by GitHub Actions and served
by Pages at drobilica.com/apt. Never commit the private signing key; it is a GitHub secret.

## Checks

Before pushing: `bash -n build.sh upload.sh source-manifest.sh` (and `shellcheck build.sh upload.sh source-manifest.sh` if installed).
After pushing: confirm the `publish` workflow went green and `https://drobilica.com/apt/` lists
the expected packages.

## How changes are made

Follow the shared workflow and owner approval rules in [pupin-docs/CLAUDE.md](../pupin-docs/CLAUDE.md).
The work queue is in [pupin-docs/docs/features.md](../pupin-docs/docs/features.md).
