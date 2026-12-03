-- | Connectivity and minimum cuts by exhaustive search, straight from the
-- definitions, for small graphs and networks.
module BruteForce
  ( isConnected
  , bruteVertexConnectivity
  , bruteEdgeConnectivity
  , bruteLocalVertexSeparator
  , bruteLocalEdgeCut
  , bruteMinCut
  , subsetsOfSize
  ) where

import Data.Set (Set)
import qualified Data.Set as Set

import Data.Graph.Connectivity (Graph, Vertex, edges, vertices)

-- | The subsets of the given size, as lists.
subsetsOfSize :: Int -> [a] -> [[a]]
subsetsOfSize 0 _ = [[]]
subsetsOfSize _ [] = []
subsetsOfSize k (x : xs) = map (x :) (subsetsOfSize (k - 1) xs) ++ subsetsOfSize k xs

-- | The vertices reachable from a vertex.
reachable :: [(Vertex, Vertex)] -> Vertex -> Set Vertex
reachable es v0 = go (Set.singleton v0) [v0]
 where
  go seen [] = seen
  go seen (u : rest) =
    let new = [w | (a, b) <- es, (x, w) <- [(a, b), (b, a)], x == u, not (Set.member w seen)]
     in go (foldl' (flip Set.insert) seen new) (new ++ rest)

-- | Whether the graph with these vertices and edges is connected (the graph
-- with no vertex counts as connected).
isConnected :: [Vertex] -> [(Vertex, Vertex)] -> Bool
isConnected [] _ = True
isConnected vs@(v : _) es = reachable es v == Set.fromList vs

firstOr :: a -> [a] -> a
firstOr d [] = d
firstOr _ (x : _) = x

-- | \(\kappa(G)\): the fewest vertices whose removal leaves a disconnected
-- graph or at most one vertex.
bruteVertexConnectivity :: Graph -> Int
bruteVertexConnectivity g =
  firstOr
    n
    [ k
    | k <- [0 .. n]
    , s <- subsetsOfSize k vs
    , let removed = Set.fromList s
          rest = filter (`Set.notMember` removed) vs
          es = [(a, b) | (a, b) <- edges g, Set.notMember a removed, Set.notMember b removed]
    , length rest <= 1 || not (isConnected rest es)
    ]
 where
  vs = vertices g
  n = length vs

-- | \(\lambda(G)\): the fewest edges whose removal leaves a disconnected graph;
-- 0 for fewer than two vertices.
bruteEdgeConnectivity :: Graph -> Int
bruteEdgeConnectivity g
  | length vs <= 1 = 0
  | otherwise =
      firstOr
        m
        [ k
        | k <- [0 .. m]
        , f <- subsetsOfSize k es
        , let removed = Set.fromList f
        , not (isConnected vs (filter (`Set.notMember` removed) es))
        ]
 where
  vs = vertices g
  es = edges g
  m = length es

-- | The fewest vertices other than s and t whose removal separates the
-- non-adjacent vertices s and t.
bruteLocalVertexSeparator :: Graph -> Vertex -> Vertex -> Int
bruteLocalVertexSeparator g s t =
  firstOr
    (length others)
    [ k
    | k <- [0 .. length others]
    , sep <- subsetsOfSize k others
    , let removed = Set.fromList sep
          es = [(a, b) | (a, b) <- edges g, Set.notMember a removed, Set.notMember b removed]
    , Set.notMember t (reachable es s)
    ]
 where
  others = filter (`notElem` [s, t]) (vertices g)

-- | The fewest edges whose removal separates s and t.
bruteLocalEdgeCut :: Graph -> Vertex -> Vertex -> Int
bruteLocalEdgeCut g s t =
  firstOr
    m
    [ k
    | k <- [0 .. m]
    , f <- subsetsOfSize k es
    , let removed = Set.fromList f
    , Set.notMember t (reachable (filter (`Set.notMember` removed) es) s)
    ]
 where
  es = edges g
  m = length es

-- | The capacity of a minimum s–t cut: the least, over the sets S of vertices
-- with s in S and t not, of the capacities of the arcs from S to its
-- complement. Loops and capacities below 1 count as nothing, as in
-- 'Data.Graph.Connectivity.MaxFlow.network'.
bruteMinCut :: [(Vertex, Vertex, Int)] -> Vertex -> Vertex -> Int
bruteMinCut arcList s t = minimum [cutCapacity (Set.fromList (s : side)) | side <- sides]
 where
  vs = Set.toList (Set.fromList (concat [[u, v] | (u, v, _) <- arcList]))
  others = filter (`notElem` [s, t]) vs
  sides = concat [subsetsOfSize k others | k <- [0 .. length others]]
  cutCapacity side =
    sum [c | (u, v, c) <- arcList, u /= v, c > 0, Set.member u side, Set.notMember v side]
