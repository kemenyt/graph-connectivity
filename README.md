# graph-connectivity

[![CI](https://github.com/kemenyt/graph-connectivity/actions/workflows/ci.yml/badge.svg)](https://github.com/kemenyt/graph-connectivity/actions/workflows/ci.yml)

How many vertices, or how many edges, must be removed to disconnect a graph? This Haskell
library and command-line tool computes the **vertex connectivity** $\kappa(G)$ and the
**edge connectivity** $\lambda(G)$ of a finite undirected graph. Through Menger's theorem
each becomes the least of a number of maximum flows in networks with unit capacities. The
flows are computed by the FIFO push–relabel algorithm of Goldberg and Tarjan, written on
persistent maps. The tests check the answers against brute force on thousands of random
graphs.

```console
$ graph-connectivity examples/petersen.txt
vertices:            10
edges:               15
minimum degree:      3
vertex connectivity: 3
edge connectivity:   3
```

**Contents:** [Usage](#usage) ·
[Connectivity](#connectivity) · [Menger's theorem](#mengers-theorem) ·
[Flows and cuts](#flows-and-cuts) · [The two reductions](#the-two-reductions) ·
[Push–relabel](#pushrelabel) · [Data structures](#data-structures) ·
[Complexity](#complexity) · [Building and testing](#building-and-testing) ·
[Since 2018](#since-2018) · [References](#references)

## Usage

### The command line

`graph-connectivity [FILE]` reads a graph from `FILE`, or from standard input if `FILE` is
missing or `-`. Each line holds one edge as two integers, or a single integer for a vertex
that may have no edges. Blank lines and anything after `#` are ignored, and loops and
repeated edges are dropped.

```console
$ graph-connectivity examples/whitney.txt
vertices:            8
edges:               14
minimum degree:      3
vertex connectivity: 1
edge connectivity:   2
$ printf '1 2\n2 3\n3 1\n4\n' | graph-connectivity
vertices:            4
edges:               3
minimum degree:      0
vertex connectivity: 0
edge connectivity:   0
$ printf '1 2\n2 x\n' | graph-connectivity
<stdin>:2: expected one or two integers, found "2 x"
```

A malformed line or a file that cannot be read exits with status 1; an unknown option or
more than one argument exits with 2, after the usage text.

### The library

| `Data.Graph.Connectivity` | |
|---|---|
| `Graph`, `fromEdges`, `mkGraph`, `vertices`, `edges` | a simple undirected graph on `Int` vertices, from a list of edges (and, with `mkGraph`, extra vertices) |
| `vertexConnectivity`, `edgeConnectivity` | $\kappa(G)$ and $\lambda(G)$ |
| `localVertexConnectivity`, `localEdgeConnectivity` | the largest number of internally disjoint, or edge-disjoint, paths between two vertices; `Nothing` for a vertex and itself or a vertex not in the graph |
| `minimumDegree` | $\delta(G)$ |

`Data.Graph.Connectivity.MaxFlow` exposes the flow algorithm (`network`, `maxFlow`) and
`Data.Graph.Connectivity.Queue` its queue. Every function is total.

```haskell
ghci> import Data.Graph.Connectivity
ghci> let g = fromEdges [(1,2),(1,3),(1,4),(2,3),(2,4),(3,4),(4,5),(4,6),(4,7),(5,6),(5,7),(6,7)]
ghci> (vertexConnectivity g, edgeConnectivity g, minimumDegree g)  -- two K4 sharing vertex 4
(1,3,3)
ghci> localVertexConnectivity g 1 5
Just 1
ghci> localEdgeConnectivity g 1 5
Just 3
ghci> import Data.Graph.Connectivity.MaxFlow
ghci> maxFlow (network [(1,2,2),(1,3,1),(2,3,1),(2,4,1),(3,4,1)]) 1 4
Flow {flowValue = 2, flowOnArcs = fromList [((1,2),2),((2,3),1),((2,4),1),((3,4),1)]}
```

## Connectivity

Let $G = (V, E)$ be a finite simple undirected graph with $n$ vertices and $m$ edges, and
write $G - S$ for $G$ without the vertices in $S$ and their edges, and $G - F$ for $G$
without the edges in $F$.

- A set $S \subseteq V$ is a **separating set** (a vertex cut) if $G - S$ is disconnected.
  The **vertex connectivity** is the size of a smallest set whose removal disconnects $G$
  or leaves at most one vertex:

```math
\kappa(G) = \min \lbrace\, |S| : S \subseteq V,\ G - S \text{ is disconnected or has at most one vertex} \,\rbrace .
```

- A set $F \subseteq E$ is an **edge cut** if $G - F$ is disconnected. For $n \ge 2$ the
  **edge connectivity** is

```math
\lambda(G) = \min \lbrace\, |F| : F \subseteq E,\ G - F \text{ is disconnected} \,\rbrace .
```

- $\delta(G)$ is the **minimum degree**.
- For two distinct vertices $s$ and $t$, the **local** connectivities $\kappa(s,t)$ and
  $\lambda(s,t)$ are the fewest vertices (other than $s$ and $t$, which must not be
  adjacent) and the fewest edges whose removal leaves no path from $s$ to $t$.

$G$ is **$k$-connected** if $\kappa(G) \ge k$ and **$k$-edge-connected** if
$\lambda(G) \ge k$. "Or has at most one vertex" is what makes complete graphs work: no set
of vertices disconnects $K_n$, but removing $n - 1$ of them leaves one, so
$\kappa(K_n) = n - 1$ (West's convention). The conventions for small graphs, which the code
follows and the tests check:

| Graph | $\kappa$ | $\lambda$ | $\delta$ |
|---|---|---|---|
| no vertices ($K_0$) | 0 | 0 | 0 |
| one vertex ($K_1$) | 0 | 0 | 0 |
| disconnected | 0 | 0 | any |
| complete, $K_n$ with $n \ge 2$ | $n - 1$ | $n - 1$ | $n - 1$ |

### Whitney's inequality

For every graph (Whitney, 1932),

```math
\kappa(G) \;\le\; \lambda(G) \;\le\; \delta(G).
```

Removing the $\delta$ edges at a vertex of minimum degree isolates it, so
$\lambda \le \delta$. For $\kappa \le \lambda$: a disconnected graph has
$\kappa = \lambda = 0$, and $K_n$ has $\kappa = \lambda = n - 1$. So let $G$ be connected
and not complete, and let $F$ be a minimum edge
cut between $X$ and $Y = V \setminus X$. If every vertex of $X$ were adjacent to every
vertex of $Y$, then $|F| = |X| \cdot |Y| \ge |X| + |Y| - 1 = n - 1 \ge \kappa$. Otherwise take
non-adjacent $x \in X$ and $y \in Y$, and from each edge of $F$ choose its end in $X$,
unless that end is $x$, in which case choose its end in $Y$ (a neighbour of $x$, so not
$y$). The chosen set has at most $|F|$ vertices, contains neither $x$ nor $y$, and meets
every $x$–$y$ path, since such a path crosses $F$. So $\kappa \le |F| = \lambda$.

Both inequalities can be strict. In [`examples/whitney.txt`](examples/whitney.txt), two
copies of $K_4$ are joined by the edges 1–5 and 1–6. Removing vertex 1 disconnects it,
removing those two edges does too, and every vertex has degree at least 3, so
$1 = \kappa \lt \lambda = 2 \lt \delta = 3$:

```mermaid
graph LR
  1 --- 2 & 3 & 4
  2 --- 3 & 4
  3 --- 4
  5 --- 6 & 7 & 8
  6 --- 7 & 8
  7 --- 8
  1 --- 5
  1 --- 6
```

## Menger's theorem

Menger's theorem (1927) turns a minimum over cuts into a maximum over paths. Paths from $s$ to $t$
are **internally disjoint** if they share no vertex but $s$ and $t$, and **edge-disjoint**
if they share no edge.

- **Vertex form.** If $s$ and $t$ are distinct and not adjacent, the fewest vertices
  separating $s$ from $t$ equals the largest number of internally disjoint $s$–$t$ paths.
- **Edge form.** If $s \ne t$, the fewest edges separating $s$ from $t$ equals the largest
  number of edge-disjoint $s$–$t$ paths.

One direction is easy: $k$ disjoint paths need $k$ different vertices (or edges) to cut
them all. The content is the other direction, that a smallest cut is always matched by as
many disjoint paths. The global versions follow: $G$ is $k$-connected if and only if it
has more than $k$ vertices and every two vertices are joined by $k$ internally disjoint
paths (Whitney, 1932), and $k$-edge-connected if and only if every two vertices are joined
by $k$ edge-disjoint paths.

This is what makes connectivity computable. Straight from the definitions, a smallest edge
cut separates some pair of vertices, and a smallest separating set of a graph that is not
complete separates some pair of non-adjacent vertices, so

```math
\lambda(G) = \min_{s \ne t} \lambda(s,t),
\qquad
\kappa(G) = \min_{s,\,t \text{ not adjacent}} \kappa(s,t) \quad (G \text{ not complete}),
```

and Menger turns each local value into a number of disjoint paths. A maximum flow counts
disjoint paths.

## Flows and cuts

A **network** is a directed graph with a capacity $c(u,v) \ge 0$ on every arc, a
**source** $s$ and a **sink** $t$. A **flow** $f$ assigns every arc a value with
$0 \le f(u,v) \le c(u,v)$, and conserves flow at every vertex $v \ne s, t$: what enters
equals what leaves. Its **value** $|f|$ is the net flow into $t$. An **$s$–$t$ cut** is a set
$S$ of vertices with $s \in S$ and $t \notin S$. Its capacity $c(S)$ is the total capacity
of the arcs leaving $S$. All the flow must cross from $S$ to its complement, so
$|f| \le c(S)$ for every flow and every cut. The **max-flow min-cut theorem** (Ford and
Fulkerson, 1956) says that equality is reached:

```math
\max_{f} |f| \;=\; \min_{S} c(S).
```

With integer capacities there is a maximum flow with integer values. Push–relabel finds
one, since it only ever adds and subtracts integers. With **unit capacities** an integral
flow of value $k$ falls apart into $k$ arc-disjoint $s$–$t$ paths and some cycles: follow
units of flow out of $s$. A minimum cut is then a smallest set of arcs whose removal
leaves no $s$–$t$ path. So max-flow min-cut on a unit network is exactly Menger's theorem
for arc-disjoint paths, and each connectivity takes one more step.

## The two reductions

### Edge connectivity: n − 1 flows

Every edge $uv$ becomes two arcs, $(u,v)$ and $(v,u)$, of capacity 1. Edge-disjoint paths
of $G$ give arc-disjoint paths of the network. Conversely, a flow that uses both $(u,v)$
and $(v,u)$ can cancel them, so a maximum flow gives as many edge-disjoint paths. Hence
$\lambda(s,t)$ is the value of a maximum flow from $s$ to $t$.

One vertex $s$ can stay fixed. A smallest edge cut $F$ splits the vertices into a side
containing $s$ and a non-empty other side; for any $t$ on the other side,
$\lambda(s,t) \le |F|$. So

```math
\lambda(G) = \min_{t \ne s} \lambda(s,t),
```

which is $n - 1$ flow computations. `edgeConnectivity` takes $s$ to be the smallest
vertex.

### Vertex connectivity: splitting vertices

Flows limit arcs, not vertices, so every vertex $v$ is split in two: $v_{\mathrm{in}}$
receives the arcs that enter $v$, $v_{\mathrm{out}}$ sends the arcs that leave it, and one
arc $v_{\mathrm{in}} \to v_{\mathrm{out}}$ of capacity 1 joins them. Every edge $uv$
becomes the arcs $u_{\mathrm{out}} \to v_{\mathrm{in}}$ and
$v_{\mathrm{out}} \to u_{\mathrm{in}}$, also of capacity 1. Around a vertex $v$ with
neighbours $u$ and $w$:

```mermaid
graph LR
  u_out["u out"] --> v_in["v in"]
  w_out["w out"] --> v_in
  v_in -- "capacity 1" --> v_out["v out"]
  v_out --> u_in["u in"]
  v_out --> w_in["w in"]
```

A flow from $s_{\mathrm{out}}$ to $t_{\mathrm{in}}$ can pass through an inner vertex $v$
only along $v_{\mathrm{in}} \to v_{\mathrm{out}}$, so at most one unit passes through $v$.
Arc-disjoint paths in this network are therefore internally disjoint paths of $G$, and the
other way round. If $s$ and $t$ are not adjacent, some minimum cut consists of split arcs
only. Arcs into $s_{\mathrm{in}}$ lie on no simple path and can be dropped. Every path
through any other cut arc $u_{\mathrm{out}} \to v_{\mathrm{in}}$ goes on along $v$'s split
arc, the only arc out of $v_{\mathrm{in}}$, and came along $u$'s, the only arc into
$u_{\mathrm{out}}$ unless $u = s$. So the cut arc can be swapped for the split arc of $v$,
or of $u$ if $v = t$, as $u = s$ and $v = t$ cannot both hold. The split arcs of such a cut
are a set of vertices separating $s$ from $t$, so the maximum flow is $\kappa(s,t)$. If $s$
and $t$ are adjacent, the arc
$s_{\mathrm{out}} \to t_{\mathrm{in}}$ is one more path. That is what
`localVertexConnectivity` returns.

The code numbers the $i$-th vertex's halves $2i$ and $2i+1$. The 2018 version named them
$v$ and $-v$, which breaks for the vertex 0 and for negative vertices ([below](#since-2018)).

### Which pairs

Trying every non-adjacent pair would take up to $\binom{n}{2}$ flows. Far fewer are needed,
by an idea of Even (1975): a smallest separating set cannot contain all of the first
$\kappa + 1$ vertices, so flows from those suffice. The code orders the vertices
$v_1 \lt v_2 \lt \dots \lt v_n$, starts with $k = n - 1$, and for $i = 1, 2, \dots$ as long as
$i \le k + 1$ sets

```math
k \leftarrow \min\bigl(k,\ \min \lbrace \kappa(v_i, v_j) : j > i,\ v_j \text{ not adjacent to } v_i \rbrace\bigr).
```

If $G$ is complete, no pair is tried and $k = n - 1$. Otherwise let $S$ be a smallest
separating set. Among $v_1, \dots, v_{\kappa+1}$ some $v_i$ lies outside $S$, and some
vertex $u$ lies in another component of $G - S$. $u$ is not adjacent to $v_i$, and the
pair is tried at step $i$ or, if $u$ comes first, at the step of $u$. Every step up to
$\kappa + 1$ runs because $k$ never drops below $\kappa$. So $k$ reaches $\kappa(G)$ within
$\kappa + 1$ steps, and each step tries at most $n - 1 - \delta$ non-neighbours:

```math
\text{flow computations} \;\le\; (\kappa + 1)(n - 1 - \delta) \;\le\; n^2/4 .
```

The tests check this selection, and the fixed source for $\lambda$, against the least local
value over *all* pairs.

| | Flow computations | Network |
|---|---|---|
| $\lambda$, this code | $n - 1$ | $n$ vertices, $2m$ arcs |
| $\kappa$, this code | at most $(\kappa+1)(n-1-\delta)$ | $2n$ vertices, $n + 2m$ arcs |
| either, the 2018 version | $n(n-1)/2$ | the same |

Better bounds are known. Even and Tarjan (1975) run Dinic's algorithm, which on unit
networks takes $O(n^{2/3} m)$ time per flow (unit arc capacities) and $O(n^{1/2} m)$ (unit
vertex capacities, as after splitting). They state $O(n^{5/3} m)$ for $\lambda$ and
$O(n^{1/2} m^2)$ for $\kappa$; the latter is $O(\kappa n)$ flows, as above, with
$\kappa n \le \delta n \le 2m$. Edge connectivity does not need flows at all: Stoer and
Wagner (1997) find a minimum cut in $O(nm + n^2 \log n)$ by repeated maximum-adjacency
orderings.

## Push–relabel

Augmenting-path algorithms keep a valid flow and look for a path to improve it.
Push–relabel (Goldberg and Tarjan, 1988) works the other way round. It keeps a flow that
may break conservation, and repairs it locally until it is valid.

### Preflows, excess and heights

A **preflow** respects the capacities but only requires that no vertex other than $s$
sends more than it receives. The **excess** of $v$ is

```math
e(v) = \sum_{u} f(u,v) - \sum_{w} f(v,w) \;\ge\; 0 \qquad (v \ne s),
```

and $v \ne s, t$ is **active** if $e(v) \gt 0$. The **residual capacity**
$r(u,v) = c(u,v) - f(u,v) + f(v,u)$ is how much more can be sent from $u$ to $v$, by
filling $(u,v)$ or by sending back flow on $(v,u)$. Arcs with $r(u,v) \gt 0$ form the
**residual network**. Every vertex has a **height** $h(v)$, a non-negative integer. The
heights are **valid** if

```math
h(s) = n, \qquad h(t) = 0, \qquad h(u) \le h(v) + 1 \ \text{ for every residual arc } (u,v).
```

A residual arc can go down at most one level. A simple path has at most $n - 1$ arcs, but
$s$ is $n$ levels above $t$, so **no residual path leads from $s$ to $t$**. If the preflow
is a flow, it is therefore maximum: a flow is maximum exactly when no augmenting path is
left (Ford and Fulkerson).

### Push and relabel

The algorithm starts with every arc out of $s$ saturated, $h(s) = n$, and every other
height 0, which is valid. Then, while some vertex is active, it applies one of two
operations to an active vertex $u$:

- **Push** along an **admissible** arc $(u,v)$, one with $r(u,v) \gt 0$ and
  $h(u) = h(v) + 1$: send $\delta = \min(e(u), r(u,v))$. The push is **saturating** if
  $\delta = r(u,v)$. Otherwise it is **non-saturating** and leaves $e(u) = 0$. The new
  residual arc $(v,u)$ goes up, so the heights stay valid.
- **Relabel** $u$ when it has no admissible arc:
  $h(u) \leftarrow 1 + \min \lbrace h(v) : r(u,v) \gt 0 \rbrace$. That is the highest value
  that keeps the heights valid, and it is more than $h(u)$.

An active vertex always has a residual path back to $s$, along which its excess came, so
its height never exceeds $h(s) + n - 1 = 2n - 1$. Each vertex is therefore relabelled
fewer than $2n$ times, fewer than $2n^2$ relabels in all. Each arc is saturated $O(n)$
times, $O(nm)$ saturating pushes. Any order of operations ends with a maximum flow. The
order decides how many non-saturating pushes there are: $O(n^2 m)$ in general.

### The FIFO rule: O(n³)

The FIFO algorithm keeps the active vertices in a first-in, first-out queue. It
**discharges** the vertex at the front: it pushes along that vertex's arcs in order until
the excess is gone, or it runs out of arcs, relabels the vertex and puts it at the back of
the queue. Vertices that become active join at the back. Each vertex keeps a **current
arc**, where its last scan stopped. An arc found inadmissible stays so until its tail is
relabelled, so the next scan resumes there, and each vertex scans its arcs once per height
it takes.

Group the discharges into passes: the first pass is the initial queue, and each later pass
is the vertices that joined during the one before. Let $\Phi$ be the largest height of an
active vertex. A pass without a relabel moves every excess at least one level down, so
$\Phi$ decreases. $\Phi$ only increases when heights do, by less than $2n^2$ in total.
So there are $O(n^2)$ passes. Each pass discharges each vertex at most once, and a
discharge makes at most one non-saturating push, its last. Goldberg and Tarjan conclude
that the FIFO algorithm takes $O(n^3)$ time with arrays.

This code follows that scheme: `discharge`, the current arc as the rest of an adjacency
list, relabel to one above the lowest residual neighbour, the vertex to the back of the
queue after a relabel.

### The gap heuristic

On its own, push–relabel can be slow when excess cannot reach the sink. Such excess has to
go back to $s$, and to get there its vertices must climb above $h(s) = n$ by relabels,
often two of them in turns, each lifted just above the other. The **gap** rule (Cherkassky
and Goldberg, 1997) cuts this short. When a relabel leaves no vertex at some height $g \lt n$, nothing above $g$
can reach $t$, because a residual path drops at most one level per arc. So every vertex
with $g \lt h(v) \lt n$ is lifted to $n$ at once. Heights stay valid and only grow, so the
bounds above still hold. The code counts the vertices at each height to see gaps. On the
random graph with 200 vertices in the [timings](#complexity), the rule took the time from
356 s to 3.9 s.

### A worked example

The network of the test ["ends the README's worked example"](test/MaxFlowSpec.hs), with
$s, a, b, t$ numbered 1 to 4, so $n = 4$:

```mermaid
graph LR
  s((s)) -- 2 --> a((a))
  s -- 1 --> b((b))
  a -- 1 --> b
  a -- 1 --> t((t))
  b -- 1 --> t
```

The code does this (the queue is shown before each discharge, front first):

| Step | Queue | What happens | $h(a)$ | $h(b)$ | $e(a)$ | $e(b)$ | $e(t)$ |
|---|---|---|---|---|---|---|---|
| start | | $h(s) = 4$; saturate $s \to a$ (2) and $s \to b$ (1) | 0 | 0 | 2 | 1 | 0 |
| 1 | a, b | $a$ has no admissible arc: relabel to $1 + \min(h(s), h(b), h(t)) = 1$ | 1 | 0 | 2 | 1 | 0 |
| 2 | b, a | relabel $b$ to 1 | 1 | 1 | 2 | 1 | 0 |
| 3 | a, b | push 1 along $a \to t$ (saturating); relabel $a$ to $1 + h(b) = 2$ | 2 | 1 | 1 | 1 | 1 |
| 4 | b, a | push 1 along $b \to t$; $b$ is done | 2 | 1 | 1 | 0 | 2 |
| 5 | a | push 1 along $a \to b$; $a$ is done, $b$ is active again | 2 | 1 | 0 | 1 | 2 |
| 6 | b | $b \to t$ is full: relabel $b$ to $1 + h(a) = 3$. No vertex is left at height 1: **gap**, $a$ and $b$ go to 4 | 4 | 4 | 0 | 1 | 2 |
| 7 | b | relabel $b$ to $1 + \min(h(s), h(a)) = 5$ | 4 | 5 | 0 | 1 | 2 |
| 8 | b | push 1 along $b \to s$: the unit goes back | 4 | 5 | 0 | 0 | 2 |

The queue is empty. The flow has value $e(t) = 2$: two units along $s \to a$, one on
through $a \to t$ and one through $a \to b \to t$, while $b$'s unit from $s$ went back.
The cut $S = \lbrace s, a, b \rbrace$ has capacity 2, so the flow is maximum. Without the
gap at step 6, $a$ and $b$ would pass the unit back and forth: two more pushes and one
more relabel here, many more in larger networks.

## Data structures

Everything lives in persistent structures from `containers`:

| What | Structure |
|---|---|
| the graph | `Map Vertex (Set Vertex)`: each vertex with its neighbours |
| the network's capacities | `Map (Vertex, Vertex) Int`; parallel arcs add up |
| the residual network's arcs at $u$ | `Map Vertex [Vertex]`: the vertices $v$ with an arc $(u,v)$ or $(v,u)$, sorted |
| residual capacities $r(u,v)$ | `Map (Vertex, Vertex) Int` |
| excesses, heights | `Map Vertex Int` |
| current arcs | `Map Vertex [Vertex]`: the rest of the vertex's list from its current arc |
| vertices per height, for gaps | `Map Int Int` |
| the active vertices | `Queue Vertex`, two lists |

**The queue** is a pair of lists, as in the 2018 version. `push` conses onto the *inbox*.
`pop` takes from the *outbox* and, when the outbox is empty, reverses the inbox into it.
`push` costs $O(1)$. A reversal costs one step per element, but each element is moved
once, so any $k$ operations from the empty queue cost $O(k)$: $O(1)$ amortized each. The
bound needs **single-threaded** use: popping the same old version of a queue again and
again would repeat its reversal every time, since persistence lets the "saved" cost be
spent twice (Okasaki, 1998). The push–relabel loop passes each version on and never looks
back, so the bound holds. A vertex joins the queue when its excess turns positive, or
after a relabel, while it is out of the queue, so it is never queued twice and the queue
needs no membership test.

**Maps instead of arrays.** `Data.Map` is a size-balanced binary tree. A lookup takes
$O(\log n)$ time, and an update copies the $O(\log n)$ nodes on the path to the key and
leaves the old version intact. Where an imperative implementation reads and writes arrays
in $O(1)$, this one pays a factor $O(\log n)$ in time, plus the allocation of the copied
nodes, on every push, relabel and arc scan. In return each state of the algorithm is an
immutable value, the current arc is just a suffix of an adjacency list, and the code stays
close to the definitions. `Data.Map.Strict` and strict record fields keep the state
evaluated, so no chains of thunks build up. Mutable unboxed arrays in the `ST` monad would
remove the logarithm. `IntMap`, a Patricia tree whose operations take $O(\min(n, W))$ for
$W$-bit keys, would likely lower the constant.

## Complexity

Per maximum flow, on a network with $n$ vertices and $m$ arcs:

- $O(n^3)$ pushes (FIFO), each a few map updates: $O(\log n)$;
- fewer than $2n^2$ relabels, each a scan of the vertex's arcs; with the current-arc scans
  that is $O(nm)$ arc visits, $O(\log n)$ each;
- at most one gap per relabel, each a pass over the heights, $O(n)$, and each vertex is
  lifted at most once;

in all $O((n^3 + nm) \log n) = O(n^3 \log n)$. For a graph with $n$ vertices and $m$
edges:

| | Flows | Network | Worst case |
|---|---|---|---|
| `edgeConnectivity` | $n - 1$ | $n$ vertices, $2m$ arcs | $O(n^4 \log n)$ |
| `vertexConnectivity` | $\le (\kappa+1)(n-1-\delta)$ | $2n$ vertices, $n + 2m$ arcs | $O((\kappa + 1)(n - \delta) \cdot n^3 \log n)$ |

These bounds are far from tight on unit networks, where a flow's value is at most the
source's degree. Measured wall-clock times of the executable on an AMD Ryzen 9 7900, one
run each, and of the 2018 version on some of the same graphs. $Q_d$ is the
$d$-dimensional hypercube, and $G(n, p)$ one random graph with each edge present with
probability $p$.

| Graph | $n$ | $m$ | $\kappa$ | $\lambda$ | This version | 2018 version |
|---|---|---|---|---|---|---|
| Petersen | 10 | 15 | 3 | 3 | 0.01 s | |
| $Q_5$ | 32 | 80 | 5 | 5 | 0.04 s | 1.0 s |
| $Q_7$ | 128 | 448 | 7 | 7 | 1.3 s | |
| $K_{20}$ | 20 | 190 | 19 | 19 | 0.01 s | 0.3 s |
| $K_{40}$ | 40 | 780 | 39 | 39 | 0.03 s | |
| $G(50, 0.2)$ | 50 | 227 | 3 | 3 | 0.1 s | 179 s |
| $G(100, 0.1)$ | 100 | 508 | 3 | 3 | 0.8 s | |
| $G(200, 0.05)$ | 200 | 1025 | 4 | 4 | 3.9 s | |

Complete graphs are quick because $\kappa$ then needs no flow at all. Without the gap rule,
$G(100, 0.1)$ took 16 s and $G(200, 0.05)$ 356 s.

## Building and testing

With [GHC](https://www.haskell.org/ghcup/) 9.10 and cabal-install (tested with GHC 9.10.3
and cabal-install 3.16):

```console
$ cabal build
$ cabal test
$ cabal run graph-connectivity -- examples/petersen.txt
```

`cabal.project` fixes the Hackage `index-state`, so a clean build resolves the test
dependencies (hspec, QuickCheck) to the same versions every time. There is no freeze file:
it would also pin the GHC boot packages, and with them the compiler. The library itself
needs only `base` and `containers`.

With [Nix](https://nixos.org/) and flakes (the flake covers Linux and macOS, on x86-64 and
ARM):

```console
$ nix run . -- examples/petersen.txt   # build and run the executable
$ nix build                            # build the package; this runs the tests
$ nix develop                          # a shell with GHC, cabal and the test dependencies
```

`cabal test` runs 88 examples in about five seconds:

- the five examples of the 2018 version's comments;
- classic graphs with known answers: paths, cycles, $K_1$ to $K_8$, $K_{m,n}$, the
  Petersen graph, the hypercubes $Q_0$ to $Q_5$, a cut vertex, a bridge, the graph above
  with $\kappa \lt \lambda \lt \delta$, disconnected graphs, and the graphs with no vertex and
  with one;
- regressions for the 2018 version's bugs;
- QuickCheck properties on random graphs with at most 7 to 12 vertices, depending on the
  property, labelled from −10 to 10, 1000 cases each per run: agreement with brute force
  (removing every subset of vertices, or of edges, by increasing size), Whitney's
  inequality, the pair selection and the fixed source against all pairs, Menger for the
  local connectivities against
  brute-force separators, and invariance under relabelling the vertices and under the
  order, direction, repetition and loops of the edge list;
- for the flow module, 2000 random networks with parallel and opposite arcs: the flow
  respects capacities and conservation, and its value equals a minimum cut found by trying
  every cut; and the queue against a list.

## Since 2018

This started in 2018 as a single file, `connectivity.hs`, with the same reductions and the
same FIFO push–relabel. It is now a package, and the history keeps the original. Checked
against brute force, the original was right on 3,000 random graphs whose vertices were
numbered from 1, but:

- **The vertex 0 looped forever** in `vertexConnectivity`, and **negative vertices gave
  wrong answers**: the triangle on $-1, 1, 2$ had vertex connectivity 0, and so did the
  single edge $(0, 1)$. The split named $v$'s halves $v$ and $-v$, which collide for 0 and
  between $v$ and $-v$.
- An empty edge list crashed (`minimum []`), and a vertex with only a loop vanished,
  making `[(1,1),(2,3)]` connected.
- Residual capacities were computed as if every adjacent pair had capacity 1 both ways. On
  the split network this let the algorithm "push" back along arcs that carried no flow.
  Those pushes were invisible to its excess count, so they wasted work without changing
  the answer.
- The excess was recounted from all adjacency lists, $O(n + m)$, several times per step.
  Membership in the queue was a linear search, each push moved one unit, and a relabel
  added 1.

The structure is the author's: the queue with its inbox and outbox, `initGoldberg` and
`goldberg`, and the bidirected and split networks. The rest has been rewritten: the public
`Data.Map.Strict` API instead of `Data.Map.Internal`, total functions, maintained excesses,
Goldberg and Tarjan's discharge with current arcs and exact relabels, the gap rule,
$n - 1$ flows for $\lambda$ and the pair selection above for $\kappa$ instead of all
$\binom{n}{2}$ pairs, and graphs with isolated vertices.

## References

- K. Menger. Zur allgemeinen Kurventheorie. *Fundamenta Mathematicae* 10, 96–115, 1927.
- H. Whitney. Congruent graphs and the connectivity of graphs. *American Journal of
  Mathematics* 54, 150–168, 1932.
- L. R. Ford and D. R. Fulkerson. Maximal flow through a network. *Canadian Journal of
  Mathematics* 8, 399–404, 1956.
- S. Even and R. E. Tarjan. Network flow and testing graph connectivity. *SIAM Journal on
  Computing* 4(4), 507–518, 1975.
- S. Even. An algorithm for determining whether the connectivity of a graph is at least
  k. *SIAM Journal on Computing* 4(3), 393–396, 1975.
- A. V. Goldberg and R. E. Tarjan. A new approach to the maximum-flow problem. *Journal of
  the ACM* 35(4), 921–940, 1988.
- B. V. Cherkassky and A. V. Goldberg. On implementing the push–relabel method for the
  maximum flow problem. *Algorithmica* 19, 390–410, 1997.
- M. Stoer and F. Wagner. A simple min-cut algorithm. *Journal of the ACM* 44(4),
  585–591, 1997.
- C. Okasaki. *Purely Functional Data Structures*. Cambridge University Press, 1998.
- R. K. Ahuja, T. L. Magnanti and J. B. Orlin. *Network Flows: Theory, Algorithms, and
  Applications*. Prentice Hall, 1993. Preflow-push and the FIFO rule.
- R. Diestel. *Graph Theory*. Springer, Graduate Texts in Mathematics 173. Connectivity
  and Menger's theorem.
- D. B. West. *Introduction to Graph Theory*, 2nd edition. Prentice Hall, 2001. The
  definition of $\kappa$ used here.

## Licence

[MIT](LICENSE).
