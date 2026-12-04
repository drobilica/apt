# apt

The signed apt repository for [pupinOS](https://github.com/drobilica/pupinOS), served at
**https://drobilica.com/apt**. pupinOS images already have it set up.

## Adding it by hand

On Debian trixie, arm64:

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

Signing key fingerprint: `74A680D9858A0E8D987DADBE2A55514FC90F7A2E`
([pupinos-archive-keyring.asc](pupinos-archive-keyring.asc)).

## How it works

Package files are assets of the `pool` release; no binaries are kept in git. Projects add
packages with [`upload.sh`](upload.sh), which uploads them and starts the
[publish workflow](.github/workflows/publish.yml). That workflow keeps the newest three
versions of each package, builds the index with `apt-ftparchive`, signs it and deploys it
to GitHub Pages.

## License

The scripts are [MIT](LICENSE). Each package carries its own license in
`/usr/share/doc/<package>/copyright`.
