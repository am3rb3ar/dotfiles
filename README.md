# Dot Files

Personal configuration files, managed with [chezmoi](https://www.chezmoi.io/).
Each machine belongs to exactly one **context**, which you choose once at `chezmoi init`.
The contexts are defined in `.chezmoidata/contexts.toml`.

| | **personal** | **work** |
|---|---|---|
| Shared config (shell, nvim, git, terminal, ...) | yes | yes |
| Context-only config | no | yes |
| Encrypted values | no (none yet) | yes |
| Needs | chezmoi | chezmoi, `age` 1.3+, 1Password |
| Platform | macOS or Linux | **macOS with Homebrew only** |

To add another context (for example a client), see "Add a context".

## Install

Install chezmoi first:

| System | How to install chezmoi |
|---|---|
| macOS (Homebrew) | `brew install chezmoi` |
| Arch | `sudo pacman -S chezmoi` |
| Debian / Ubuntu | the one-liner below, or the `.deb` from the [releases page](https://github.com/twpayne/chezmoi/releases) |
| Anything else | the one-liner below |

Then fetch and apply this repo:

```bash
chezmoi init --apply am3rb3ar
```

The one-liner installs chezmoi to `~/.local/bin` and runs the same `init --apply` in one step:

```bash
sh -c "$(curl -fsLS https://get.chezmoi.io/lb)" -- init --apply am3rb3ar
```

`chezmoi init` asks two questions and saves the answers in `~/.config/chezmoi/chezmoi.toml`:

- **Which context is this machine**: one of the names in `.chezmoidata/contexts.toml`.
  A context that has encrypted data needs extra setup (see "Work context").
- **Configure zsh**: `yes` lets chezmoi manage `~/.config/zsh`.
- **Path to the age key file**: where the private age key of this machine lives (default `~/.config/chezmoi/key.txt`).
  It is asked once, and only contexts with encrypted data use it.
  You can point it anywhere, for example a folder on an encrypted volume.
  Machines that were set up before this question existed use the default path until you run `chezmoi init` again.

## Encrypted values

Values that must not be public live in one age-encrypted TOML file per context, `.chezmoitemplates/<context>-data.toml.age`.
Templates decrypt the file of a context while they render.
A machine holds only the key of its own context, so it can never read the data of another context.

| Part | Purpose |
|---|---|
| `.chezmoidata/contexts.toml` | One table per context: the public `recipient`, and where the key is stored in 1Password (`op_vault`, `op_item`, optional `op_account`). |
| `.chezmoitemplates/<context>-data.toml.age` | The encrypted values of one context. Safe to publish. chezmoi never deploys it. |
| The key file (`key_file`) | The private age key of this machine (mode 0600), at the path you gave at `chezmoi init`. Never commit it. |
| 1Password document | The only backup of that key. |
| `.chezmoi.toml.tmpl` | Asks for the context, and turns on age when the context has a `recipient`. |
| `run_before_00-fetch-age-key.sh.tmpl` | Fetches the key from 1Password when the key file is missing. |
| `scripts/secret-data` | Lists, shows, edits and checks the encrypted file of this machine's context. |

The key is post-quantum (ML-KEM-768 + X25519).
The age built into chezmoi cannot use it, so the config sets `useBuiltinAge = false` and chezmoi calls the external `age`.

### Requirements

A machine of a context that has encrypted data needs these:

| Need | macOS | Arch | Debian / Ubuntu |
|---|---|---|---|
| `age` 1.3 or newer | `brew install age` | `sudo pacman -S age` | `sudo apt install age`. If `age --version` is older than 1.3, use the binary from the age releases page. |
| 1Password CLI (`op`) | `brew install --cask 1password-cli` | see the [1Password docs](https://developer.1password.com/docs/cli/get-started/) | see the 1Password docs |
| Python 3.11+ (only for `scripts/secret-data`) | `brew install python` (the system Python is too old) | check `python3 --version` | check `python3 --version` |

Sign in to the 1Password desktop app and turn on *Settings > Developer > Integrate with 1Password CLI*.
The fetch script installs `age` and `op` itself when Homebrew exists, and otherwise only prints what is missing.

### Everyday commands

```bash
# List section and key names (no values).
scripts/secret-data keys

# Print the decrypted TOML (this prints the values!).
scripts/secret-data show

# Edit a private temp copy, validate it, encrypt it again.
scripts/secret-data edit

# Check the file, the template keys, and that no private key is in the repo.
scripts/secret-data check

# Print the path of the file.
scripts/secret-data path

# After an edit: commit it, then render the templates again.
git add .chezmoitemplates/<context>-data.toml.age
git commit -m "data: <what changed>"
chezmoi apply
```

The commands work on the file of this machine's context.
To use another existing file, set `DATA_FILE=<path>`.

### Use values in a template

A template reads encrypted values through a variable that it binds in its first line.
There are two patterns.

**Pattern 1: a block for one context.**
The variable is named after the context, for example `$work`, and you use it only inside that context's guard:

```
{{- $work := dict -}}{{- if eq .context "work" -}}{{- $work = include ".chezmoitemplates/work-data.toml.age" | decrypt | fromToml -}}{{- end -}}
[accounts]
{{ if eq .context "work" -}}
work-account = {{ $work.cool_cli.work_account }}
{{- end }}
```

**Pattern 2: a shared line whose secret value differs per context.**
The variable `$ctx` holds the file of the machine's own context, whichever it is:

```
{{- $ctx := dict -}}
{{- if stat (joinPath .chezmoi.sourceDir (printf ".chezmoitemplates/%s-data.toml.age" .context)) -}}{{- $ctx = include (printf ".chezmoitemplates/%s-data.toml.age" .context) | decrypt | fromToml -}}{{- end -}}
[accounts]
account = {{ $ctx.cool_cli.account }}
```

Every context that renders this template must have `cool_cli.account` in its own data file.
A context with no data file gets an empty `$ctx`, so use `hasKey $ctx "cool_cli"` to skip the line there.

Other rules for templates:

- Do not use a variable outside the guard of its context, because it is empty there.
- For values that are not secret, use a lookup instead of a data file: `{{ index (dict "work" "us-east-1" "personal" "eu-west-1") .context }}`.
- To test a context, write `{{ if eq .context "work" }}`, `{{ if ne .context "work" }}` or `{{ if has .context (list "client-a" "client-b") }}`.
  For readability, you can name a local flag, for example `{{- $isWork := eq .context "work" -}}`.
- To write one line per entry, use `range` over a table, so that new entries need no template change.
- To skip a file in some contexts, add its target path (for example `.config/cool-cli/**`) to a block such as `{{ if ne .context "work" -}}` in `.chezmoiignore`.

### Add a tool config that contains a secret

The example is `~/.config/cool-cli/config.toml`, which contains `work-account = 123456789` under `[accounts]`.
In the commands below, `123456789` stands for the secret value that must stay out of git.
Replace it with your real value when you run the `grep` checks.
Each `grep` searches for that exact text, and "expect: no output" means the plaintext value is not in any file you could commit.

**Option A: encrypt only the value** (the default; the rest of the file stays readable in git).

```bash
# 1. Copy the file into the repo.
#    This is PLAIN TEXT, and nothing is staged or committed.
chezmoi add ~/.config/cool-cli/config.toml

# 2. Turn it into a template (the source becomes config.toml.tmpl).
chezmoi chattr +template ~/.config/cool-cli/config.toml

# 3. Add [cool_cli] with work_account = "123456789" to the encrypted data.
#    Use underscores in key names.
scripts/secret-data edit

# 4. Change the template to pattern 1 above.
chezmoi edit ~/.config/cool-cli/config.toml

# 5. Check the result.
FILE="$(chezmoi source-path ~/.config/cool-cli/config.toml)"

# expect: ok on every line
scripts/secret-data check

# expect: no output (the render equals your live file)
chezmoi diff

# expect: the original file
chezmoi execute-template < "$FILE"

# expect: no work-account line
chezmoi execute-template --override-data '{"context":"personal"}' < "$FILE"

# expect: no output
git grep -nI 123456789

# 6. Commit only these files.
git add .chezmoitemplates/work-data.toml.age \
        dot_config/cool-cli/config.toml.tmpl

# expect: no output
git diff --cached | grep 123456789

git commit
```

If only one context uses the tool, you can drop the guard and ignore the file in the other contexts through `.chezmoiignore`.

**Option B: encrypt the whole file** (git then shows no readable diff).

Add the file with encryption.
chezmoi stores it as `dot_config/cool-cli/encrypted_config.toml.age`, with no plaintext copy:

```bash
chezmoi add --encrypt ~/.config/cool-cli/config.toml
```

Then ignore the file in `.chezmoiignore` for every context without a key, because those contexts fail with `encryption not configured`.
Check and commit:

```bash
# expect: no output
git grep -nI 123456789

git add dot_config/cool-cli/encrypted_config.toml.age .chezmoiignore

# expect: no output
git diff --cached | grep 123456789

git commit
```

To edit the file later, run `chezmoi edit ~/.config/cool-cli/config.toml`, which decrypts it and encrypts it again.

- The two `grep` commands are your leak check for values, because `scripts/secret-data check` does not know your plaintext values.
- `scripts/secret-data check` does fail if any file in the repo contains an age private key, whatever its name or location.
- Never use `git add -A`, because it can stage a plaintext file.
- If you staged a plaintext file, run `git restore --staged <file>`, and if you committed it, rewrite the history.

### Add a context

Each context needs its own key and its own data file, so that contexts stay isolated.
The steps use "client-a" as the example.

1. **Generate the key** on a machine of that context, and keep it in that context's 1Password:
   ```bash
   # Use the path you will give at `chezmoi init`.
   KEY=~/.config/chezmoi/key.txt
   age-keygen -pq -o "$KEY"

   # Print the public recipient (age1pq1...).
   age-keygen -y "$KEY"

   # Store the private key in 1Password.
   op document create "$KEY" \
     --title "chezmoi age key (client-a)" \
     --vault "<vault>"
   ```
   If that 1Password is a second account, add `--account <sign-in address>`, and set `op_account` in step 2.
2. **Add the context** to `.chezmoidata/contexts.toml`:
   ```toml
   [contexts.client-a]
   recipient = "<public recipient from step 1>"
   op_vault = "<vault>"
   op_item = "chezmoi age key (client-a)"
   ```
   The init template, the fetch script and the helper read this table, so none of them needs a code change.
3. **Create the data file.**
   Write the plaintext TOML **outside** the repo, and encrypt it to the recipient (this works on any machine, with any context):
   ```bash
   age -a -r "<public recipient>" \
     -o .chezmoitemplates/client-a-data.toml.age \
     "$TMPDIR/client-a.toml"
   rm "$TMPDIR/client-a.toml"
   ```
4. **Use it in templates** with pattern 1 (`$client_a` bound to `client-a-data.toml.age`, guard `eq .context "client-a"`), or with pattern 2.
   Then run `DATA_FILE=.chezmoitemplates/client-a-data.toml.age scripts/secret-data check`.
5. **Test the isolation** before you commit.
   On a machine of another context, `chezmoi decrypt .chezmoitemplates/client-a-data.toml.age` must fail with `no identity matched any of the recipients`.
   The templates must still render on that machine.
6. **Set up a machine of the new context.**
   Run `chezmoi init`, choose `client-a`, give the key file path, and run `chezmoi apply`, which fetches the key.

Keep these rules in mind:

- A machine holds one key.
  If a machine must read two contexts, list both keys under `identities = [...]` and `recipients = [...]` in `[age]`, and expect that `chezmoi encrypt` then encrypts to every recipient.
- Commit only `.age` files.
  Never write the plaintext TOML inside the repo (`scripts/secret-data edit` uses a private temp directory for this reason).

### Rotate or lose the key

Rotate (work context shown; use the matching file, vault and item for another context):

```bash
# The key file of this machine.
KEY="$(chezmoi execute-template '{{ .key_file }}')"

# Make a new key. Decrypt the data with the OLD key first.
age-keygen -pq -o "$KEY.new"
scripts/secret-data show > "$TMPDIR/data.toml"

# Put the output of `age-keygen -y "$KEY.new"` into the context's
# `recipient` in .chezmoidata/contexts.toml.
# Then regenerate the config (it does not ask again).
chezmoi init

# Encrypt the data with the new recipient.
chezmoi encrypt "$TMPDIR/data.toml" \
  --output .chezmoitemplates/work-data.toml.age

# Replace the key file and its 1Password copy.
mv "$KEY.new" "$KEY"
op document edit "chezmoi age key" "$KEY" --vault Employee

# Clean up, check, and commit.
rm "$TMPDIR/data.toml"
scripts/secret-data check
git commit -am "rotate age key"
```

If the key file is lost, run `chezmoi apply`, which fetches it again from 1Password.
If the 1Password item and every key file are lost, the data is gone: rebuild the values by hand and encrypt them with a new key.
To keep the key off disk (optional, not implemented), either fetch it in the `run_before_` script on every apply and delete it in a `run_after_` script, or wrap `age` so that it reads the key from `op`.
Neither change needs the data to be encrypted again.

## Work context

The work context needs macOS and Homebrew.
It adds work-only config and decrypts `.chezmoitemplates/work-data.toml.age` into the template variable `$work`.
The key is the 1Password document `chezmoi age key` in vault `Employee`.

1. Sign in to the 1Password app and turn on the CLI integration (see "Requirements").
2. Follow "Install" and choose `work`.
   The first `chezmoi apply` installs `age` and `op` if needed, and fetches the key.
3. Check the result:
   ```bash
   # expect: -rw-------
   ls -l "$(chezmoi execute-template '{{ .key_file }}')"

   # expect: age-command ok
   chezmoi doctor

   # expect: four ok lines
   scripts/secret-data check

   # expect: no output
   chezmoi diff
   ```

Linux work machines are not supported, because of these gaps:

- The fetch script installs `age` and `op` only with `brew`.
- Some work-only shell files export certificate paths that exist only on macOS, which would break TLS.
- Some aliases and `PATH` entries point to `/opt/homebrew` or `/Applications` (harmless, but dead).
- Some distros ship `age` older than 1.3.

## Personal context

The personal context needs only "Install", on macOS or Linux.
It has no `recipient` in `.chezmoidata/contexts.toml`, so it has no encrypted values and no key.
To add some, give it a key as in "Add a context".

## Troubleshooting

| Symptom | Fix |
|---|---|
| `no identity matched` or `no such file` for the key | The key is missing. Run `chezmoi apply`, or `op document get "<op_item>" --vault "<op_vault>" --out-file "<key_file>"` (the item names are in `.chezmoidata/contexts.toml`, and `chezmoi data` shows `key_file`). |
| The key fetch fails, or `op` is not signed in | Unlock the 1Password app, turn on the CLI integration, check that `op vault list` shows the vault, then run `chezmoi apply` again. |
| `unknown recipient type` or `invalid type "age1pq"` | Upgrade `age` to 1.3+. Check that `useBuiltinAge = false` is in `~/.config/chezmoi/chezmoi.toml`. |
| `encryption not configured` | A context without a key renders an encrypted file. Ignore the file in that context in `.chezmoiignore`. |
| `map has no entry for key "context"` | This machine was set up before contexts existed. Run `chezmoi init --promptChoice "Which context is this machine=<context>" --promptBool "Configure zsh=<true or false>"`. |
| `map has no entry for key "..."` (another key) | A template uses a variable outside the guard of its context, or a key is missing from the data file. Run `scripts/secret-data check`. |
| A machine behaves like the wrong context | Check `chezmoi data \| grep context`. Fix `[data] context` in `~/.config/chezmoi/chezmoi.toml`, or run `chezmoi init`. |

## Before making the repo public

1. Run `scripts/secret-data show` for each context, then `git grep -nI <value>` for each value: expect no output.
2. Run `git log --all --oneline -S '<value>'` for each value: expect no output, or rewrite the history first.
3. Read the file names, comments and `.chezmoiignore` entries, because they are public too.
   A file named after a company tool tells every reader which tools you use at work.
   Rename or remove such names if they must stay private.
4. Run `scripts/secret-data check`: it must say `ok: no age private key in the repo`.
   You can also run `git grep -nIE 'AGE-SECRET-KEY-(PQ-)?[0-9A-Z]{20,}' $(git rev-list --all)`, which searches every commit: expect no output.

## Further reading

| Topic | chezmoi docs |
|---|---|
| Encryption, age, 1Password | [Encryption](https://www.chezmoi.io/user-guide/encryption/), [age](https://www.chezmoi.io/user-guide/encryption/age/), [1Password](https://www.chezmoi.io/user-guide/password-managers/1password/) |
| Templates | [Templating](https://www.chezmoi.io/user-guide/templating/), [`decrypt`](https://www.chezmoi.io/reference/templates/functions/decrypt/), [`include`](https://www.chezmoi.io/reference/templates/functions/include/), [Manage machine-to-machine differences](https://www.chezmoi.io/user-guide/manage-machine-to-machine-differences/) |
| `.chezmoi.toml.tmpl`, its prompts and `.chezmoidata` | [Config file templates](https://www.chezmoi.io/reference/special-files/chezmoi-format-tmpl/), [`promptChoiceOnce`](https://www.chezmoi.io/reference/templates/init-functions/promptChoiceOnce/), [`.chezmoidata`](https://www.chezmoi.io/reference/special-files/chezmoidata-format/) |
| Scripts and special files | [Use scripts to perform actions](https://www.chezmoi.io/user-guide/use-scripts-to-perform-actions/), [`.chezmoiignore`](https://www.chezmoi.io/reference/special-files/chezmoiignore/), [Include files from elsewhere](https://www.chezmoi.io/user-guide/include-files-from-elsewhere/) |
