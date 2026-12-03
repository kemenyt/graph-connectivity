-- |
-- Module      : Data.Graph.Connectivity
-- Description : Vertex and edge connectivity of undirected graphs, by maximum flow
--
-- The vertex connectivity \(\kappa(G)\) and the edge connectivity
-- \(\lambda(G)\) of a finite simple undirected graph \(G\).
--
-- By Menger's theorem, the smallest number of vertices (or edges) whose
-- removal separates two vertices \(s\) and \(t\) is the largest number of
-- \(s\)–\(t\) paths that share no inner vertex (or no edge), and that number
-- is the value of a maximum flow in a network with unit capacities. The
-- connectivity of the graph is the least of these over pairs of vertices.
--
-- * 'edgeConnectivity': every edge becomes two opposite arcs of capacity 1;
--   one vertex \(s\) is fixed, and \(\lambda(G)\) is the least maximum flow from
--   \(s\) to another vertex: \(n - 1\) flow computations.
-- * 'vertexConnectivity': every vertex \(v\) becomes an arc of capacity 1 from
--   \(v_{\mathrm{in}}\) to \(v_{\mathrm{out}}\), and every edge \(uv\) the arcs
--   \(u_{\mathrm{out}} v_{\mathrm{in}}\) and \(v_{\mathrm{out}} u_{\mathrm{in}}\);
--   a flow from \(s_{\mathrm{out}}\) to \(t_{\mathrm{in}}\) then counts paths that
--   share no inner vertex. After an idea of Even (1975), only non-adjacent pairs
--   \(\{v_i, v_j\}\) with \(i \le k + 1\) are tried, \(k\) the least value so far:
--   at most \((\kappa + 1)(n - 1 - \delta)\) flow computations.
--
-- The flows are computed by "Data.Graph.Connectivity.MaxFlow".
--
-- Conventions: the complete graph \(K_n\) has \(\kappa = n - 1\); a graph with
-- fewer than two vertices has \(\kappa = \lambda = 0\), and the graph with none
-- has minimum degree 0.
module Data.Graph.Connectivity
  ( -- * Graphs
    Vertex
  , Graph
  , fromEdges
  , mkGraph
  , vertices
  , edges
  , minimumDegree
    -- * Connectivity
  , vertexConnectivity
  , edgeConnectivity
    -- * Local connectivity
  , localVertexConnectivity
  , localEdgeConnectivity
  ) where

import Data.Map.Strict (Map)
import qualified Data.Map.Strict as Map
import Data.Set (Set)
import qualified Data.Set as Set

import Data.Graph.Connectivity.MaxFlow (Flow (..), Network, Vertex, maxFlow, network)

-- | A finite simple undirected graph: no loops, no multiple edges.
newtype Graph = Graph (Map Vertex (Set Vertex))
  -- ^ Every vertex, with the set of its neighbours.
  deriving (Eq)

instance Show Graph where
  showsPrec d g =
    showParen (d > 10) $
      showString "mkGraph " . showsPrec 11 (vertices g) . showChar ' ' . showsPrec 11 (edges g)

-- | The graph of a list of undirected edges; its vertices are their ends.
--
-- An edge may appear more than once and in either direction; it counts once.
-- Loops are dropped, but their vertex stays in the graph.
--
-- >>> fromEdges [(1,2),(2,3),(3,2),(3,3),(4,4)]
-- mkGraph [1,2,3,4] [(1,2),(2,3)]
fromEdges :: [(Vertex, Vertex)] -> Graph
fromEdges = mkGraph []

-- | The graph with the given vertices and edges, as 'fromEdges' builds it, plus
-- the listed vertices, so that a graph can have isolated vertices.
--
-- >>> mkGraph [5] [(1,2)]
-- mkGraph [1,2,5] [(1,2)]
mkGraph :: [Vertex] -> [(Vertex, Vertex)] -> Graph
mkGraph vs es = Graph (Map.unionWith Set.union adjacency isolated)
 where
  isolated = Map.fromList [(v, Set.empty) | v <- vs ++ concat [[u, w] | (u, w) <- es]]
  adjacency =
    Map.fromListWith
      Set.union
      (concat [[(u, Set.singleton w), (w, Set.singleton u)] | (u, w) <- es, u /= w])

-- | The vertices, in increasing order.
vertices :: Graph -> [Vertex]
vertices (Graph adj) = Map.keys adj

-- | The edges, each once as @(u, v)@ with @u < v@, in increasing order.
edges :: Graph -> [(Vertex, Vertex)]
edges (Graph adj) = [(u, v) | (u, ns) <- Map.toAscList adj, v <- Set.toAscList ns, u < v]

-- | The minimum degree \(\delta(G)\); 0 for the graph with no vertices.
minimumDegree :: Graph -> Int
minimumDegree (Graph adj) = case map Set.size (Map.elems adj) of
  [] -> 0
  d : ds -> foldl' min d ds

-- | The edge connectivity \(\lambda(G)\): the fewest edges whose removal
-- disconnects the graph; 0 if it is disconnected or has fewer than two
-- vertices.
--
-- Computed as the least of \(n - 1\) maximum flows, from the smallest vertex to
-- each of the others.
--
-- >>> edgeConnectivity (fromEdges [(1,2),(1,3),(1,4),(2,3),(2,4),(3,4),(4,5),(4,6),(4,7),(5,6),(5,7),(6,7)])
-- 3
edgeConnectivity :: Graph -> Int
edgeConnectivity g = case vertices g of
  s : ts@(_ : _) -> least [flowValue (maxFlow net s t) | t <- ts]
  _ -> 0
 where
  net = edgeNetwork g

-- | The vertex connectivity \(\kappa(G)\): the fewest vertices whose removal
-- disconnects the graph or leaves a single vertex; so \(\kappa(K_n) = n - 1\),
-- and 0 if the graph is disconnected or has fewer than two vertices.
--
-- Computed as the least maximum flow in the split network over some pairs of
-- non-adjacent vertices: with the vertices \(v_1 < \dots < v_n\) and \(k\) the
-- least value found so far (initially \(n - 1\)), each \(v_i\) with
-- \(i \le k + 1\) is paired with every later vertex it is not adjacent to.
--
-- >>> vertexConnectivity (fromEdges [(1,2),(1,3),(1,4),(2,3),(2,4),(3,4),(4,5),(4,6),(4,7),(5,6),(5,7),(6,7)])
-- 1
vertexConnectivity :: Graph -> Int
vertexConnectivity g@(Graph adj)
  | n <= 1 = 0
  | otherwise = go (n - 1) (zip [1 ..] (Map.toAscList adj))
 where
  n = Map.size adj
  net = splitNetwork g
  go :: Int -> [(Int, (Vertex, Set Vertex))] -> Int
  go k ((i, (s, ns)) : rest)
    | i <= k + 1 =
        go (foldl' min k [splitFlow g net s t | (_, (t, _)) <- rest, not (Set.member t ns)]) rest
  go k _ = k

-- | The local vertex connectivity of two distinct vertices \(s\) and \(t\):
-- the largest number of \(s\)–\(t\) paths that share no vertex but their ends.
-- If \(s\) and \(t\) are not adjacent, it is also the fewest vertices whose
-- removal separates them (Menger); if they are, the edge \(st\) is one of the
-- paths. 'Nothing' if \(s = t\) or either is not a vertex.
--
-- >>> localVertexConnectivity (fromEdges [(1,2),(2,3),(3,4),(4,1)]) 1 3
-- Just 2
localVertexConnectivity :: Graph -> Vertex -> Vertex -> Maybe Int
localVertexConnectivity g s t
  | s /= t && isVertex g s && isVertex g t = Just (splitFlow g (splitNetwork g) s t)
  | otherwise = Nothing

-- | The local edge connectivity of two distinct vertices \(s\) and \(t\): the
-- largest number of \(s\)–\(t\) paths that share no edge, which is also the
-- fewest edges whose removal separates them (Menger). 'Nothing' if \(s = t\) or
-- either is not a vertex.
--
-- >>> localEdgeConnectivity (fromEdges [(1,2),(2,3),(3,4),(4,1)]) 1 3
-- Just 2
localEdgeConnectivity :: Graph -> Vertex -> Vertex -> Maybe Int
localEdgeConnectivity g s t
  | s /= t && isVertex g s && isVertex g t = Just (flowValue (maxFlow (edgeNetwork g) s t))
  | otherwise = Nothing

isVertex :: Graph -> Vertex -> Bool
isVertex (Graph adj) v = Map.member v adj

-- The least element of a list, 0 for the empty list.
least :: [Int] -> Int
least [] = 0
least (x : xs) = foldl' min x xs

-- Every edge uv as two opposite arcs of capacity 1: a flow of value k from s
-- to t is k paths that share no edge.
edgeNetwork :: Graph -> Network
edgeNetwork (Graph adj) = network [(u, v, 1) | (u, ns) <- Map.toAscList adj, v <- Set.toAscList ns]

-- The split network: the i-th vertex v (from 0) becomes v_in = 2i and
-- v_out = 2i + 1, joined by an arc of capacity 1; every edge uv becomes the
-- arcs u_out -> v_in and v_out -> u_in, of capacity 1. Every path from s_out to
-- t_in crosses an inner vertex v through its arc v_in -> v_out, so paths that
-- share no arc share no inner vertex.
--
-- (The 2018 version named v_out v and v_in -v, which breaks on the vertex 0
-- and on negative vertices.)
splitNetwork :: Graph -> Network
splitNetwork (Graph adj) = network (inner ++ outer)
 where
  inner = [(vIn i, vOut i, 1) | i <- [0 .. Map.size adj - 1]]
  outer =
    [ (vOut i, vIn j, 1)
    | (i, ns) <- zip [0 ..] (Map.elems adj)
    , v <- Set.toAscList ns
    , Just j <- [Map.lookupIndex v adj]
    ]

vIn, vOut :: Int -> Vertex
vIn i = 2 * i
vOut i = 2 * i + 1

-- The maximum flow from s_out to t_in in the split network.
splitFlow :: Graph -> Network -> Vertex -> Vertex -> Int
splitFlow (Graph adj) net s t = case (Map.lookupIndex s adj, Map.lookupIndex t adj) of
  (Just i, Just j) -> flowValue (maxFlow net (vOut i) (vIn j))
  _ -> 0
