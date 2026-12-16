# apt

The signed APT repository for [pupinOS](https://github.com/drobilica/pupinOS) and
Pupin Desktop, served at
**https://drobilica.com/apt**. pupinOS images already have it set up.

## Adding it by hand

On Debian trixie (ARM64) or Linux Mint 22 (amd64):

```sh
sudo curl -fsSLo /usr/share/keyrings/pupinos-archive-keyring.pgp https://drobilica.com/apt/pupinos-archive-keyring.pgp
sudo tee /etc/apt/sources.list.d/pupinos.sources <<SRC
Types: deb
URIs: https://drobilica.com/apt
Suites: trixie
Components: main
Signed-By: /usr/share/keyrings/pupinos-archive-keyring.pgp
SRC
sudo apt update
```

On amd64, install `pupin-desktop` and open **Pupin Desktop** from the application
menu. Desktop packages and their source are available in the
[SDK releases](https://github.com/drobilica/pupin-sdk/releases).

Signing key fingerprint: `74A680D9858A0E8D987DADBE2A55514FC90F7A2E`
([pupinos-archive-keyring.asc](pupinos-archive-keyring.asc)).

## How it works

No binaries are kept in git. The [publish workflow](.github/workflows/publish.yml) collects
`.deb` files from the published releases of the repos listed in [`sources`](sources) and
from this repo's `pool` release, which other projects fill with [`upload.sh`](upload.sh).
It keeps the newest three versions of each package, builds the index with
`apt-ftparchive`, signs it and deploys it to GitHub Pages. The OS release tag, SHA-256 and filename for each approved asset are listed in
[approved-os.tsv](approved-os.tsv). Only reviewed OS packages and Imager metadata
from that release can enter the index. Each source downloads separately. Conflicting
package identities, changed approved files or missing approvals for required files
stop publication. Keep approved assets available until their entries are retired.
The pool is read-only during publication. An index retention limit does not delete uploads.

The workflow fingerprints approvals and source assets on dispatch and hourly checks.
The initial rollout checks every deployment until the policy marker is live. Use `[preserve-packages]` in a maintenance push commit message to require identical
package paths and hashes against both currently signed indexes before deployment.

## License

The scripts are [MIT](LICENSE). Each package carries its own license in
`/usr/share/doc/<package>/copyright`.
