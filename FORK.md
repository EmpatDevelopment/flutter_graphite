# Fork of `graphite` 1.2.1 (CMMS-518)

Branch `cmms-518` of `EmpatDevelopment/flutter_graphite`, cut from upstream
`lempiy/flutter_graphite` at `e69b211` — the commit published as 1.2.1, the latest
release. The CMMS Ship app pins it by commit through `dependency_overrides` in its
`pubspec.yaml`. Remove that override to go back to the published package; nothing else
in the app depends on this fork.

## Why a fork

The app's flowchart froze on large projects (CMMS-518). Every build of `DirectGraph`
lays the whole graph out again, and two parts of that layout grew much faster than the
number of nodes:

- `GraphiteCanvas` placed each node by summing the widths of the columns to its left
  and the heights of the rows above it, rescanning the matrix for every term, and did it
  again for both ends of every edge: cubic in the node count.
- `Graph.traverse()` found each node's incomes with `Matrix.find` / `Matrix.findNode`,
  which walk every cell, and walked every row for each vertical-collision check:
  quadratic.

Measured in `flutter test` on a Mac (debug VM), five-level trees, one rebuild frame of a
`DirectGraph` with a coloured box and one `Text` per node:

| Nodes | 1.2.1: traverse / rebuild frame | this fork: traverse / rebuild frame |
|---:|---:|---:|
| 91 | 2.6 ms / 24 ms | 1.0 ms / 7 ms |
| 321 | 12 ms / 940 ms | 1.8 ms / 18 ms |
| 511 | 32 ms / 4674 ms | 1.7 ms / 16 ms |
| 2041 | 505 ms / not run (minutes) | 10 ms / 52–59 ms |

## What differs from 1.2.1

Three files under `lib/`. How the layout is computed changes; what it computes does not.

| File | Change |
|---|---|
| `lib/graphite_canvas.dart` | Column widths, row heights, their running offsets and the canvas size are computed once at the top of `build`, with the same values added in the same order; the six `_get…` helpers read from those tables. |
| `lib/core/matrix.dart` | An index from node id to its cell and the lowest occupied row of each column, kept in step by `insert`, `put`, `insertRowBefore`, `insertColumnBefore` and the `extend…` methods. New `findById` / `findNodeById` return what `find` / `findNode` return for an id test, and fall back to the scan when the index does not hold the node. `width()` reads the first row while the index is in step. |
| `lib/core/graph_matrix.dart` | The traversal's seven id searches call `findById` / `findNodeById`. |

`TraverseQueue`, the rest of `core/`, the typings, the cell widget and the edge painter are
byte-identical to 1.2.1.

## How it is checked

- `test/layout_parity_test.dart` with `test/support/layout_fixture.json`: the grid the
  traversal builds, the rectangle of every node and the points of every edge for seven
  graphs (trees of uneven depth and mixed sizes, a single chain, a wide fan, a join, a
  loop, nodes without a size), recorded from the published 1.2.1. It must pass without
  a fixture edit.
- The package's own `test/graphite_test.dart`: all four tests pass on unmodified 1.2.1
  (recorded on this branch before any change) and with this fork.
- In the app: the same parity test against the pinned fork, and a `scale`-tagged test
  asserting that the rebuild frame and the traversal grow far less than 40 times from 91
  to 511 and 2041 nodes.

## Tags

Every commit the app has pinned is tagged `cmms-518-<n>` and the branch is protected
against force-push and deletion, so a pinned commit stays reachable.

## Upstream

The two changes are meant to be offered to `lempiy/flutter_graphite` as a pull request,
without this file. If upstream releases them, the app can return to the published package
and this fork can be archived.
