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
`apt-ftparchive`, signs it and deploys it to GitHub Pages. The newest
`imager.json` among those releases is served at
[drobilica.com/apt/imager.json](https://drobilica.com/apt/imager.json) (once a pupinOS
release is tagged), the Raspberry Pi Imager list for pupinOS; it needs Imager 2.1 or newer.
The workflow runs on uploads and scheduled checks. It compares a release-asset fingerprint before downloading or signing packages; unchanged scheduled and dispatch runs exit early. Manual runs and pushes force a rebuild.

## License

The scripts are [MIT](LICENSE). Each package carries its own license in
`/usr/share/doc/<package>/copyright`.
