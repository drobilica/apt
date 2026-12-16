"""Check provenance before combining isolated downloads for the signed index."""
import hashlib
from pathlib import Path
import re
import subprocess
import sys

OS = 'drobilica/pupinOS'


def require(condition, message):
    if not condition:
        raise SystemExit(message)


def digest(path):
    with path.open('rb') as stream:
        return hashlib.file_digest(stream, 'sha256').hexdigest()


def ingest(source, tag, directory):
    approvals = {}
    for line in Path('approved-os.tsv').read_text().splitlines():
        release, sha, name = line.split('\t')
        require(name not in approvals and re.fullmatch('[0-9a-f]{64}', sha),
                f'Invalid or repeated approval for {name}')
        approvals[name] = (release, sha)

    if source == 'verify':
        for name, (_, sha) in approvals.items():
            require(digest(directory / name) == sha, f'Missing approved file {name}')
        return

    for path in sorted(directory.iterdir()):
        name = path.name
        require(path.is_file() and not path.is_symlink() and
                re.fullmatch(r'[a-zA-Z0-9][a-zA-Z0-9.+_~%:-]*\.(deb|json)', name),
                f'Invalid asset {name}')
        sha = digest(path)
        if source == OS:
            if name not in approvals or approvals[name][0] != tag:
                print(f'Skipping unapproved OS asset {name}')
                continue
            require(approvals[name] == (tag, sha), f'OS approval mismatch for {name}')
        else:
            require(name not in approvals and name != 'imager.json',
                    f'Reserved OS asset from {source}: {name}')

        if path.suffix == '.deb':
            fields = subprocess.check_output(
                ['dpkg-deb', '-f', path, 'Package', 'Version', 'Architecture'], text=True)
            meta = dict(line.split(': ', 1) for line in fields.splitlines())
            package = meta['Package']
            protected = package.startswith(('pupinos-', 'linux-image-', 'linux-headers-',
                                            'raspi-firmware', 'raspberrypi-bootloader'))
            require(protected == (source == OS), f'Unexpected source for {package}: {source}')
            identity = '\t'.join(meta[k] for k in ('Package', 'Version', 'Architecture'))
            ledger = Path('dl/.identities')
            if ledger.exists():
                for row in ledger.read_text().splitlines():
                    old, version, arch, previous, filename = row.split('\t')
                    if old != package or arch != meta['Architecture']:
                        continue
                    result = subprocess.run(['dpkg', '--compare-versions', version,
                                             'eq', meta['Version']], check=False)
                    require(result.returncode in (0, 1), 'Invalid package version')
                    if result.returncode == 0:
                        require((previous, filename) == (sha, name),
                                f'Conflicting package {identity}')
            with ledger.open('a') as out:
                print(identity, sha, name, sep='\t', file=out)
        dest = Path('dl') / name
        if dest.exists():
            require(digest(dest) == sha, f'Conflicting files for {name}')
        else:
            path.rename(dest)


if __name__ == '__main__':
    ingest(sys.argv[1], sys.argv[2], Path(sys.argv[3]))
