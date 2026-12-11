# `review paths` needs base `.rgctl` folder to store same absolute path

## Description

`rgctl review paths` compares current `.rgctl` folder with another `.rgctl` folder for the base commit.  
And the comparison depends on both `.rgctl` folders storing the same absolute path for the repository root.

To me this looks like a bug, `rgctl` should behave like Git which stores only relative paths from repo-root.

rgctl storing absolute paths also means `.rgctl` folders cannot be shared with others (check in to Git) unless all devs use:

- same absolute paths for local repo roots and
- all only either Unix-like or all Windows.

## Examples

### Example A: Python symbol is wrongly treated as 2 different symbols when absolute paths differ

> base `.rgctl` folder having different absolute paths stored results in symbol being treated as totally different.  
> But relative path to repo root is the same, it's the same symbol in same file.

- Repo-root when **head** `.rgctl` folder was created: `/FOO/test-repo`
- Repo-root when **base** `.rgctl` folder was created: `/BAR/test-repo`

Symbol `my_symbol` in `<repo-root>/src/thing/my_module.py` treated as 2 symbols in base and head:

```json
[
  {
    "stable_key": "32263106bd644f03",
    "name": "my_symbol",
    "base": null,
    "head": {
      "file": "/FOO/test-repo/src/thing/my_module.py",
      "start_line": 10,
      "end_line": 20
    }
  },
  {
    "stable_key": "93c0399ea3055cdc",
    "name": "my_symbol",
    "base": {
      "file": "/BAR/test-repo/src/thing/my_module.py",
      "start_line": 10,
      "end_line": 20
    },
    "head": null
  }
]
```

### Example B: Python symbol is treated as same symbols when absolute paths are equal

- Repo-root when **head** `.rgctl` folder was created: `/FOO/test-repo`
- Repo-root when **base** `.rgctl` folder was created: `/FOO/test-repo`

Symbol `my_symbol` in `<repo-root>/src/thing/my_module.py` treated as same symbol in base and head:

```json
[
  {
    "stable_key": "32263106bd644f03",
    "name": "_prepare_direct_gpg_keys",
    "base": {
      "file": "/home/stefan/development/github/rgctl/TESTS/review-test/test-repo/src/aicage/runtime/credential_agent/_gpg_forwarding.py",
      "start_line": 10,
      "end_line": 20
    },
    "head": {
      "file": "/home/stefan/development/github/rgctl/TESTS/review-test/test-repo/src/aicage/runtime/credential_agent/_gpg_forwarding.py",
      "start_line": 10,
      "end_line": 20
    }
  }
]
```

## To Reproduce

1. Clone repo to path `/FOO/my-repo`, checkout commit `BASE_COMMIT`
2. Create `.rgctl` folder with `rgctl discover`
3. Move `.rgctl` to other path `/OTHER`
4. Move repo to `/BAR/my-repo`, checkout commit `HEAD_COMMIT`
2. Create `.rgctl` folder with `rgctl discover`
6. Compare `head` and `base` commits to JSON file with (see further below for full command)
   ```shell
   rgctl -f json review paths ... \
     --base-ref ${BASE_COMMIT} \
     --head-ref ${HEAD_COMMIT} \
     --base-artifact /OTHER \
     > $JSON_FILE
   ```
7. Use `jq` to compare sample symbols for `{stable_key, name, base, head}` in `JSON_FILE`

## Expected Behavior

Comparison depends on **relative paths** to repo root (or the parent of the `.rgctl` folder).

## Actual Behavior

Comparison depends on same **absolute paths** when comparing head and base.

## Environment

- **rgctl version**: `v0.4.31`
- **OS**: Fedora 44 based distro
- **Rust version**: `rustc 1.99.1 (58cf8f9c3 2026-10-13)`
- **Feature flags**: -

## Minimal Reproducible Example

> This uses a new temp folder and should be safe to run

The attached
[issue-review-absolute-paths-not-repo-relative.sh](https://github.com/user-attachments/files/36195142/issue-review-absolute-paths-not-repo-relativ.sh)
reproduces the 2 scenarios:

- head and base `.rgctl` folder store **same** absolute paths
- head and base `.rgctl` folder store **different** absolute paths

for:

- repo: [aicage-dev/aicage](/aicage-dev/aicage)
- base commit: aicage-dev/aicage@cffdf0c
- head commit: aicage-dev/aicage@b467ffc
- symbols: 3 Python methods

The final output will compare the 3 symbols similar to above examples A and B:

1. for head and base at SAME absolute paths
2. for head and base at DIFFERENT absolute paths
3. print temp folder path

See attached [example-output-of-real-scenario.txt](https://github.com/user-attachments/files/36195142/example-output-of-real-scenario.txt) for the final script output.

## Additional Context

### rgctl commands

Create `.rgctl` folders with:

```shell
rgctl discover . \
  --full \
  --with-limits max-mem-mb=4096,threads=1
```

rgctl review command:

```shell
rgctl -f json review paths \
  --upstream-depth 2 \
  --downstream-depth 1 \
  --fanout 50 \
  --max-symbols 10000 \
  --full-snapshots \
  --base-ref ${BASE_COMMIT} \
  --head-ref ${HEAD_COMMIT} \
  --base-artifact "${PARENT_OF_BASE_RGCTL_FOLDER}"
  > "${OUTPUT_JSON}.json"
```
