# Dot Files

Managed with [chezmoi](https://www.chezmoi.io/). Two profiles:

| | **personal** | **work** (`work = true`) |
|---|---|---|
| Shared config (shell, nvim, git, terminal, ...) | yes | yes |
| ADI-only config (netskope certs, cargo/poetry registries, work aliases, gh work account, Claude redacted-sandbox-dir rules, work git identity + signing) | no | yes |
| Needs 1Password, `age`, an age key | **no** | yes |

`configure_zsh = true` additionally manages `~/.config/zsh`. Both flags are asked once by
`chezmoi init` and stored in `~/.config/chezmoi/chezmoi.toml` (generated from `.chezmoi.toml.tmpl`).

Work-only *values* (AWS account ID, KMS ARNs, registry/org names, ...) never appear in the repo in
clear text. They live in one age-encrypted file, `.chezmoitemplates/work-data.toml.age`, which the
templates decrypt on work machines only.

## New personal machine

```bash
sh -c "$(curl -fsLS https://get.chezmoi.io/lb)" -- init --apply am3rb3ar
# answer:  Is this a work machine -> no     Configure zsh -> yes/no as you like
```

That is all. No 1Password, no age, no key.

## New work machine

Prerequisites: Homebrew, and the **1Password desktop app signed in** with
*Settings > Developer > Integrate with 1Password CLI* switched on.

```bash
brew install chezmoi          # or the curl one-liner above
sh -c "$(curl -fsLS https://get.chezmoi.io/lb)" -- init --apply am3rb3ar
# answer:  Is this a work machine -> yes
```

What happens automatically on `chezmoi apply` (work machines only):
`run_before_00-fetch-age-key.sh` installs `age` (>= 1.3) and the 1Password CLI via brew if missing,
then runs `op document get "chezmoi age key" --vault Employee` into `~/.config/chezmoi/key.txt` (0600).
Templates then decrypt `work-data.toml.age` with that key.

Check it worked:

```bash
ls -l ~/.config/chezmoi/key.txt     # -rw-------
chezmoi doctor                      # age-command ok
scripts/work-data check             # ok: decrypts / valid TOML / every template key exists
chezmoi diff                        # should be empty
```

If the fetch fails: unlock the 1Password app, run `op vault list` (must list `Employee`), re-run `chezmoi apply`.

## Where the secrets live

- **1Password**, vault `Employee`, Document `chezmoi age key`: the age *private* key (the only backup).
- **`~/.config/chezmoi/key.txt`**: on-disk copy of that key, fetched once per machine. Never commit it.
- **`.chezmoitemplates/work-data.toml.age`**: the work values, encrypted to the key's public half. Safe to publish.
- **`.chezmoi.toml.tmpl`**: contains the key's *public* recipient (`age1pq1...`). Public by design.

The key is a post-quantum hybrid (ML-KEM-768 + X25519) from `age-keygen`. chezmoi's *built-in* age cannot
use it, so the external `age` binary (>= 1.3) is required (`useBuiltinAge = false`).

## Add or edit account IDs, names, etc.

```bash
scripts/work-data keys      # sections and key names, no values
scripts/work-data show      # decrypted TOML (prints values!)
scripts/work-data edit      # opens $VISUAL/$EDITOR on a private temp copy, validates, re-encrypts
git add .chezmoitemplates/work-data.toml.age && git commit -m "work data: <what changed>"
chezmoi apply               # re-renders the templates that read it
```

Examples (all inside `scripts/work-data edit`; no template change needed because templates `range` over these tables):

```toml
[aws.kms]                      # each entry becomes an alias:  sops-kms-<name>
my-new-key = "arn:aws:kms:us-east-1:123456789012:key/..."

[aws.profiles.my-new-profile]  # becomes alias aws-my-new-profile
profile = "real-aws-profile-name"
login = true                   # true: 'aws-login <profile> && export AWS_PROFILE=<profile>'

[cloudsmith.registries]        # cargo registry name = Cloudsmith repo (under cloudsmith.org)
new-registry = "some-repo"
```

| Section / key | Used for | Read by |
|---|---|---|
| `aws.kms.<name>` | `sops-kms-<name>` aliases | `dot_config/zsh/dot_aliases.tmpl` |
| `aws.profiles.<name>.{profile,login}` | `aws-<name>` aliases | `dot_config/zsh/dot_aliases.tmpl` |
| `aws.account_id` | reference only (not read by a template) | - |
| `paths.adi_vault` | `obsidian-vault` alias | `dot_config/zsh/dot_aliases.tmpl` |
| `cloudsmith.org`, `.registries.<name>` | cargo `[registries]` | `dot_config/cargo/config.toml.tmpl` |
| `cloudsmith.username` | `CLOUDSMITH_USERNAME` | fish `env.fish.tmpl`, zsh `private_dot_zshenv.tmpl` |
| `github.work_user` | gh `hosts.yml` | `dot_config/gh/private_hosts.yml.tmpl` |
| `github.innersource_repo`, `.claude_marketplace` | Claude plugin marketplace | `dot_claude/private_settings.json.tmpl` |
| `poetry.username`, `.registries` | poetry `auth.toml` | `dot_config/pypoetry/private_auth.toml.tmpl` |
| `hiring.{dir,files,copied_glob,copied_dir}` | Claude deny/denyWrite rules | `dot_claude/private_settings.json.tmpl` |

**A new kind of value:** add the key with `scripts/work-data edit`, then reference it in the template as
`{{ $w.section.key }}`. Every template that needs it starts with this line (copy it from any converted template):

```
{{- $w := dict -}}{{- if (default false .work) -}}{{- $w = include ".chezmoitemplates/work-data.toml.age" | decrypt | fromToml -}}{{- end -}}
```

Only use `$w` inside `{{ if (default false .work) }}` blocks (it is empty on personal machines). Then run
`scripts/work-data check`; it fails if a template references a key the data does not have.

## Rotate or lose the key

Rotate:

```bash
age-keygen -o ~/.config/chezmoi/key.new
scripts/work-data show > "$TMPDIR/wd.toml"            # decrypt with the OLD key first
# paste `age-keygen -y ~/.config/chezmoi/key.new` into [age] recipient in .chezmoi.toml.tmpl
chezmoi init                                           # regenerates ~/.config/chezmoi/chezmoi.toml
chezmoi encrypt "$TMPDIR/wd.toml" --output .chezmoitemplates/work-data.toml.age
mv ~/.config/chezmoi/key.new ~/.config/chezmoi/key.txt
op document edit "chezmoi age key" ~/.config/chezmoi/key.txt --vault Employee
rm "$TMPDIR/wd.toml"; scripts/work-data check; git commit -am "rotate age key"
```

Lost key: restore from 1Password (`op document get "chezmoi age key" --vault Employee --out-file ~/.config/chezmoi/key.txt`).
If both the 1Password item and every machine's `key.txt` are gone, the encrypted file is unrecoverable:
rebuild the values by hand (`scripts/work-data` can't help) and encrypt with a new key.

## Stricter key handling later (optional)

Today the key sits on disk (0600). To avoid that without re-encrypting anything: have the `run_before_` script
fetch it each apply and delete it in a `run_after_` script (key on disk only during apply), or use a wrapper
`age` that reads the key from `op` on the fly. The ciphertext and templates do not change.

## Troubleshooting

- **`no identity matched` / `key.txt: no such file`**: key missing. Run `chezmoi apply` (fetch script), or the
  `op document get ...` command above.
- **`op` says not signed in**: unlock the 1Password app; enable the CLI integration; `op vault list`.
- **`age: ... unknown recipient type` / `invalid type "age1pq"`**: old `age` (< 1.3) or built-in age in use.
  `brew upgrade age`; `useBuiltinAge = false` must be in `~/.config/chezmoi/chezmoi.toml`.
- **A work machine behaves like personal**: wrong profile flag. Check `chezmoi data | grep work`;
  fix with `chezmoi init` (it only re-asks if the answer is missing; edit `~/.config/chezmoi/chezmoi.toml` `[data] work`).
- **Test a template**: `chezmoi execute-template < path/to/file.tmpl`, or
  `chezmoi execute-template --override-data '{"work":false}' < file.tmpl` to see the personal render.
- **`map has no entry for key "aws"`** on a personal render: a template used `$w` outside a `work` block.

## Before making this repo public

- History rewritten so old commits no longer contain the work values (see `scripts/work-data keys` for what
  to search for): `git log --all -S'<value>'` must return nothing for each.
- The tracked `.chezmoitemplates/work-data.toml.age` is ciphertext only, and `key.txt` is not tracked
  (`git ls-files | grep -i key` shows nothing sensitive).
- The git author email (`@analog.com`) in `dot_config/git/config.tmpl` is intentionally still visible.
