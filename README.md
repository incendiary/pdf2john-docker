# pdf2john in Docker

Runs `pdf2john.pl` in a container to pull the password hash out of an encrypted
PDF, ready for [Hashcat](https://hashcat.net/hashcat/).

**Authorised use only.** Use it on files you own or have written permission to
test. It comes with no warranty, and you are responsible for how you use it.

## Build

```bash
docker build -t pdf2john .
```

## Extract a hash

Copy the PDF to `target.pdf` in an otherwise empty folder, then run from that
folder:

```bash
docker run --rm -v "$(pwd):/mount/target:ro" pdf2john
```

To name one or more files instead, give the script and the paths inside the
container:

```bash
docker run --rm -v "$(pwd):/mount/target:ro" pdf2john \
  /app/pdf2john.pl /mount/target/first.pdf /mount/target/second.pdf
```

The container runs as an unprivileged user. If only your own account can read
the file, add `--user "$(id -u):$(id -g)"` after `--rm`.

### Output

Each hash is one line on standard output, `<path>:$pdf$...`. A file that gives no
hash (damaged, not encrypted, not a PDF, or a folder) is reported on standard
error and the command exits with status 1. Hashes from the other files are still
printed.

## Crack it with Hashcat

Save the hash without the file name (this assumes the path has no `:`):

```bash
docker run --rm -v "$(pwd):/mount/target:ro" pdf2john | cut -d: -f2 > hash
```

Pick the mode from the start of the hash:

| Hash starts | PDF encryption | Mode |
|-------------|----------------|------|
| `$pdf$1*2*` | 1.1 to 1.3 (Acrobat 2 to 4) | 10400 |
| `$pdf$2*3*` or `$pdf$4*4*` | 1.4 to 1.6 (Acrobat 5 to 8) | 10500 |
| `$pdf$5*5*` | 1.7 level 3 (Acrobat 9) | 10600 |
| `$pdf$5*6*` | 1.7 level 8 (Acrobat 10 and 11) | 10700 |

```bash
hashcat -m 10700 -a 0 hash wordlist.txt
```

See Hashcat's [example hashes](https://hashcat.net/wiki/doku.php?id=example_hashes)
for other variants.

## Development

```bash
make test                       # build the image and run all tests (needs Docker)
perl tests/pdf2john.t           # parser and error tests only, without Docker
pip install pre-commit && pre-commit install
```

The pre-commit hooks run hadolint, gitleaks and basic file checks. The bundled
Perl files are left out of the style hooks.

Pull requests and a weekly run check secrets (gitleaks, TruffleHog) and run
`make test`. A `v*.*.*` tag runs the tests, then publishes the image to
`ghcr.io/incendiary/pdf2john-docker`.

## Roadmap

- [x] Hash extraction with tests in CI
- [x] Secret scanning and monthly dependency updates
- [x] Image published from version tags
- [ ] Test that an extracted hash cracks with its known password

## Licence and credits

This repository's own files are under [PolyForm Noncommercial 1.0.0](LICENSE).

`pdf2john.pl` and `lib/` are modified copies of code from
[ExifTool](https://exiftool.org/) by Phil Harvey, put together for
[John the Ripper](https://github.com/openwall/john) by Dhiru Kholia. They stay
under the same terms as Perl: see [THIRD-PARTY-NOTICES](THIRD-PARTY-NOTICES).

Claude (Anthropic) helped develop parts of this repository.
