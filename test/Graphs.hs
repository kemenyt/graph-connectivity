-- | Classic graphs with known connectivity.
module Graphs
  ( path
  , cycleGraph
  , complete
  , completeBipartite
  , petersen
  , hypercube
  , twoK4SharingAVertex
  , barbell
  , whitneyStrict
  ) where

import Data.Bits (shiftL, xor)

import Data.Graph.Connectivity (Graph, mkGraph)

-- | The path \(P_n\) on the vertices 1 to n.
path :: Int -> Graph
path n = mkGraph [1 .. n] [(i, i + 1) | i <- [1 .. n - 1]]

-- | The cycle \(C_n\), n >= 3.
cycleGraph :: Int -> Graph
cycleGraph n = mkGraph [1 .. n] ((n, 1) : [(i, i + 1) | i <- [1 .. n - 1]])

-- | The complete graph \(K_n\).
complete :: Int -> Graph
complete n = mkGraph [1 .. n] [(i, j) | i <- [1 .. n], j <- [i + 1 .. n]]

-- | The complete bipartite graph \(K_{m,n}\): 1 to m on one side, m+1 to m+n on
-- the other.
completeBipartite :: Int -> Int -> Graph
completeBipartite m n = mkGraph [1 .. m + n] [(i, m + j) | i <- [1 .. m], j <- [1 .. n]]

-- | The Petersen graph: an outer 5-cycle 0..4, an inner pentagram 5..9, and the
-- spokes i -- i+5.
petersen :: Graph
petersen = mkGraph [0 .. 9] (outer ++ spokes ++ inner)
 where
  outer = [(i, (i + 1) `mod` 5) | i <- [0 .. 4]]
  spokes = [(i, i + 5) | i <- [0 .. 4]]
  inner = [(5 + i, 5 + (i + 2) `mod` 5) | i <- [0 .. 4]]

-- | The hypercube \(Q_d\): the bit strings of length d, adjacent when they
-- differ in one bit.
hypercube :: Int -> Graph
hypercube d = mkGraph [0 .. 2 ^ d - 1] [(v, v `xor` (1 `shiftL` b)) | v <- [0 .. 2 ^ d - 1 :: Int], b <- [0 .. d - 1]]

-- | Two copies of \(K_4\) sharing the vertex 4 (the example of the 2018
-- version): a cut vertex, but no bridge.
twoK4SharingAVertex :: Graph
twoK4SharingAVertex =
  mkGraph
    []
    [(1, 2), (1, 3), (1, 4), (2, 3), (2, 4), (3, 4), (4, 5), (4, 6), (4, 7), (5, 6), (5, 7), (6, 7)]

-- | Two copies of \(K_4\), 1..4 and 5..8, joined by the bridge 4 -- 5.
barbell :: Graph
barbell = mkGraph [] (k4 0 ++ k4 4 ++ [(4, 5)])
 where
  k4 o = [(o + i, o + j) | i <- [1 .. 4], j <- [i + 1 .. 4]]

-- | Two copies of \(K_4\), 1..4 and 5..8, with the edges 1 -- 5 and 1 -- 6:
-- \(\kappa = 1 < \lambda = 2 < \delta = 3\).
whitneyStrict :: Graph
whitneyStrict = mkGraph [] (k4 0 ++ k4 4 ++ [(1, 5), (1, 6)])
 where
  k4 o = [(o + i, o + j) | i <- [1 .. 4], j <- [i + 1 .. 4]]
