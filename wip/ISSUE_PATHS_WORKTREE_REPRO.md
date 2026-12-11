# `review paths` reports a function separately on each side of a worktree comparison

- rgctl version: v0.4.31
- OS: Fedora 44 based distro

## Overview

`rgctl review paths` compares current `.rgctl` folder with another `.rgctl` folder for the base commit.  
And the comparison depends on both `.rgctl` folders having the same absolute path for the repository root.

To me this looks like a bug, `rgctl` should behave like Git which stores only relative paths from repo-root.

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
      "start_line": 112,
      "end_line": 128
    },
    "head": {
      "file": "/home/stefan/development/github/rgctl/TESTS/review-test/test-repo/src/aicage/runtime/credential_agent/_gpg_forwarding.py",
      "start_line": 116,
      "end_line": 132
    }
  }
]
```

## Reproduction

The observed comparison used these commits:

- Base: [`cffdf0c6102c9e8e9524317e0a44e0bd16c6f5ad`](https://github.com/aicage-dev/aicage/commit/cffdf0c6102c9e8e9524317e0a44e0bd16c6f5ad)
- Head: [`b467ffc7af135c31b8ae47604c6c10a9b3e46a32`](https://github.com/aicage-dev/aicage/commit/b467ffc7af135c31b8ae47604c6c10a9b3e46a32)

The following recreates the same arrangement:

```bash
# Entire setup in this path
TEST_DIR=~/development/github/rgctl/TESTS

mkdir -p "${TEST_DIR}"
cd "${TEST_DIR}"

# Clone repo, fetch the 2 commits
git clone https://github.com/aicage-dev/aicage.git
cd aicage
git fetch origin cffdf0c6102c9e8e9524317e0a44e0bd16c6f5ad b467ffc7af135c31b8ae47604c6c10a9b3e46a32

# checkout head commit, run `rgctl discover`
git checkout --detach b467ffc7af135c31b8ae47604c6c10a9b3e46a32
rgctl discover . --full --with-limits max-mem-mb=4096,threads=1

# add base commit, run `rgctl discover`
(
  git worktree add --detach ../aicage.cffdf0c6102c9e8e9524317e0a44e0bd16c6f5ad cffdf0c6102c9e8e9524317e0a44e0bd16c6f5ad
    cd ../aicage.cffdf0c6102c9e8e9524317e0a44e0bd16c6f5ad
    rgctl discover . --full --with-limits max-mem-mb=4096,threads=1
)

# Back in the head checkout
rgctl -f json review paths \
  --base-artifact ../aicage.cffdf0c6102c9e8e9524317e0a44e0bd16c6f5ad \
  --base-ref cffdf0c6102c9e8e9524317e0a44e0bd16c6f5ad \
  --head-ref b467ffc7af135c31b8ae47604c6c10a9b3e46a32 \
  --upstream-depth 2 \
  --downstream-depth 1 \
  --fanout 50 \
  --max-symbols 1000 \
  > ../aicage-review43-full.json
  
cd ..

# Show the function entries and their base/head locations
jq '.symbols[] | select(.name == "get_docker_client") | {stable_key, name, base, head}' \
  aicage-review43-full.json
```

## Compare snapshots built at the same path

Run this separate test from a fresh directory. Both revisions are indexed in the same checkout;
the base artifact is moved aside before indexing the head. `--full-snapshots` makes the review
use both pre-built snapshots. Without it, `review paths` synthesizes the head from the base.
The destination directories and output file must not already exist.

```bash
TEST_DIR=~/development/github/rgctl/TESTS
cd "$TEST_DIR"

git clone https://github.com/aicage-dev/aicage.git
cd aicage
git fetch origin cffdf0c6102c9e8e9524317e0a44e0bd16c6f5ad b467ffc7af135c31b8ae47604c6c10a9b3e46a32

git checkout --detach cffdf0c6102c9e8e9524317e0a44e0bd16c6f5ad
rgctl discover . --full --with-limits max-mem-mb=4096,threads=1
mkdir ../aicage-base
mv .rgctl ../aicage-base/.rgctl

git checkout --detach b467ffc7af135c31b8ae47604c6c10a9b3e46a32
rgctl discover . --full --with-limits max-mem-mb=4096,threads=1

rgctl -f json review paths \
  --base-artifact ../aicage-base \
  --full-snapshots \
  --base-ref cffdf0c6102c9e8e9524317e0a44e0bd16c6f5ad \
  --head-ref b467ffc7af135c31b8ae47604c6c10a9b3e46a32 \
  --upstream-depth 2 --downstream-depth 1 --fanout 50 --max-symbols 1000 \
  > ../aicage-review43-full.json
  
cd ..

jq '.symbols[] | select(.name == "get_docker_client" or .name == "_prepare_direct_gpg_keys") | {stable_key, name, base, head}' \
  aicage-review43-full.json
```

Check whether `get_docker_client` now has both `base` and `head` in one entry. The unchanged
`_prepare_direct_gpg_keys` may be absent from the report entirely; absence does not mean it was
removed. This experiment also changes head preparation from the original synthesized-head mode,
so a difference alone does not isolate checkout paths as the cause.

## Observed output from the original report

The two `get_docker_client` entries were:

| Side | Stable key | File relative to checkout | Lines | Other side |
| --- | --- | --- | --- | --- |
| Base | `c83e5aada8e79af8` | `src/aicage/docker/execution/client.py` | 16–22 | Absent |
| Head | `e1360336861d3280` | `src/aicage/docker/execution/client.py` | 27–28 | Absent |

These keys are from the earlier original report, not the new setup above. The base entry's absolute file path started with `/tmp/aicage-review43/`; the head entry's path pointed into the main
checkout. The base entry had an empty `path_after`, and the head entry had an empty `path_before`. Both entries had
`fanout: true` in the full report.

I then ran targeted comparisons, using the same refs and artifact with `--fanout 50 --max-symbols 1000` and each of:

```text
--symbol c83e5aada8e79af8
--symbol e1360336861d3280
```

Each targeted report returned its respective side only and reported no truncation. The stable keys shown above may
depend on the original checkout paths or snapshot state; inspect the full report before using them in a new checkout.
