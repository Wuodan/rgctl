# `review paths` reports a function separately on each side of a worktree comparison

## Observed behavior

With rgctl v0.4.31, a review of two commits in [aicage](https://github.com/aicage-dev/aicage) reported
`get_docker_client` in `src/aicage/docker/execution/client.py` as two symbols: one present only in the base and one
present only in the head. The function exists in both revisions, although its implementation changed.

The base snapshot was built in a detached worktree. The head snapshot already existed in the main checkout; its exact
creation command and provenance were not recorded. The absolute paths in the two reported entries differed. Whether
those paths caused the mismatch is unconfirmed.

## Reproduction

The observed comparison used these commits:

- Base: [`cffdf0c6102c9e8e9524317e0a44e0bd16c6f5ad`](https://github.com/aicage-dev/aicage/commit/cffdf0c6102c9e8e9524317e0a44e0bd16c6f5ad)
- Head: [`b467ffc7af135c31b8ae47604c6c10a9b3e46a32`](https://github.com/aicage-dev/aicage/commit/b467ffc7af135c31b8ae47604c6c10a9b3e46a32)

The commits were uploaded to GitHub but may no longer be reachable from a branch. Fetching them directly by SHA depends
on the server's object availability and fetch policy.

The following recreates the same arrangement with a freshly built head snapshot. It may differ from the original run
because the original head snapshot was pre-existing:

```bash
git clone https://github.com/aicage-dev/aicage.git aicage-review
cd aicage-review
git fetch origin cffdf0c6102c9e8e9524317e0a44e0bd16c6f5ad b467ffc7af135c31b8ae47604c6c10a9b3e46a32
git checkout --detach b467ffc7af135c31b8ae47604c6c10a9b3e46a32
rgctl discover . --with-limits max-mem-mb=4096,threads=1

git worktree add --detach /tmp/aicage-review43 cffdf0c6102c9e8e9524317e0a44e0bd16c6f5ad
(cd /tmp/aicage-review43 && rgctl discover . --with-limits max-mem-mb=4096,threads=1)

rgctl -f json review paths \
  --base-artifact /tmp/aicage-review43 \
  --base-ref cffdf0c6102c9e8e9524317e0a44e0bd16c6f5ad \
  --head-ref b467ffc7af135c31b8ae47604c6c10a9b3e46a32 \
  --upstream-depth 2 \
  --downstream-depth 1 \
  --fanout 50 \
  --max-symbols 1000 \
  > /tmp/aicage-review43-expanded.json
```

The original comparison used `--base-ref HEAD^ --head-ref HEAD`, resolving to the same commits. It used rgctl v0.4.31.
A local rgctl source checkout was at `52b662f08d0b7ee96dd6b7f5a8ccb08b7f8b587a`; it was not established whether the
installed binary was built from that commit.

## Full-pipeline variant (`--full`)

This is the requested follow-up: rebuild *both* artifacts using `discover --full`, then run the
same `review paths` command. `--full` includes the deeper `--with-cfg` discovery stage, so do not
add `--with-cfg` separately.

Run this instead of the two `rgctl discover` commands above when testing the full-pipeline variant:

```bash
# In the head checkout at b467ffc7af135c31b8ae47604c6c10a9b3e46a32
rm -rf .rgctl
rgctl discover . --full --with-limits max-mem-mb=4096,threads=1

# In the base worktree at cffdf0c6102c9e8e9524317e0a44e0bd16c6f5ad
(cd /tmp/aicage-review43 && rm -rf .rgctl && \
  rgctl discover . --full --with-limits max-mem-mb=4096,threads=1)

# Back in the head checkout
rgctl -f json review paths \
  --base-artifact /tmp/aicage-review43 \
  --base-ref cffdf0c6102c9e8e9524317e0a44e0bd16c6f5ad \
  --head-ref b467ffc7af135c31b8ae47604c6c10a9b3e46a32 \
  --upstream-depth 2 \
  --downstream-depth 1 \
  --fanout 50 \
  --max-symbols 1000 \
  > /tmp/aicage-review43-full.json
```

Compare `/tmp/aicage-review43-full.json` with the report from the default-discover reproduction.
In particular, check whether `get_docker_client` still appears as separate base-only and head-only
symbols, and record its stable key(s).

### Result

The full-pipeline run produced byte-identical output to the default-discover run:

```text
diff -u /tmp/aicage-review43-expanded.json /tmp/aicage-review43-full.json
# no output (exit status 0)
```

Therefore, enabling `--full` (including its `--with-cfg` stage) did not affect this comparison.

## Observed output

The full report contained 959 changed symbols and 54 files in scope, with 1,295 added, 1,332 removed, 19 retargeted,
and zero unchanged call edges. Top-level truncation was `symbols: false`, `fanout: true`, `depth: false`; one file,
`src/aicage/runtime/menu/_containers.py`, was unscored with reason `no_symbol`. Most symbol paths hit the shared
neighbor budget, so the aggregate call-edge counts need careful interpretation.

The two `get_docker_client` entries were:

| Side | Stable key | File relative to checkout | Lines | Other side |
| --- | --- | --- | --- | --- |
| Base | `c83e5aada8e79af8` | `src/aicage/docker/execution/client.py` | 16–22 | Absent |
| Head | `e1360336861d3280` | `src/aicage/docker/execution/client.py` | 27–28 | Absent |

The base entry's absolute file path started with `/tmp/aicage-review43/`; the head entry's path pointed into the main
checkout. The base entry had an empty `path_after`, and the head entry had an empty `path_before`. Both entries had
`fanout: true` in the full report.

I then ran targeted comparisons, using the same refs and artifact with `--fanout 50 --max-symbols 1000` and each of:

```text
--symbol c83e5aada8e79af8
--symbol e1360336861d3280
```

Each targeted report returned its respective side only and reported no truncation. The stable keys shown above may
depend on the original checkout paths or snapshot state; inspect the full report before using them in a new checkout.
