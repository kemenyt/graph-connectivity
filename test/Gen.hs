-- | Random small graphs and networks for the properties.
module Gen
  ( genGraph
  , shrinkGraph
  , SmallNetwork (..)
  , genNetwork
  ) where

import Control.Monad (filterM)
import Data.List (delete)
import Test.QuickCheck

import Data.Graph.Connectivity (Graph, Vertex, edges, mkGraph, vertices)

-- | A graph with at most the given number of vertices. The vertices are
-- distinct integers between -10 and 10, so 0 and negative vertices occur; the
-- edge density is itself random, so that sparse, dense, disconnected and
-- complete graphs all turn up. The density is the square root of a uniform
-- number, which leans towards dense graphs, whose connectivity is higher.
genGraph :: Int -> Gen Graph
genGraph maxVertices = do
  n <- chooseInt (0, maxVertices)
  vs <- take n <$> shuffle [-10 .. 10]
  p <- sqrt <$> choose (0, 1 :: Double)
  es <- filterM (const ((< p) <$> choose (0, 1))) [(u, v) | (i, u) <- zip [0 :: Int ..] vs, v <- drop (i + 1) vs]
  pure (mkGraph vs es)

-- | Smaller graphs: one vertex or one edge fewer.
shrinkGraph :: Graph -> [Graph]
shrinkGraph g =
  [mkGraph (delete v vs) [e | e@(a, b) <- es, a /= v, b /= v] | v <- vs]
    ++ [mkGraph vs (delete e es) | e <- es]
 where
  vs = vertices g
  es = edges g

-- | Arcs on at most 7 vertices with capacities from 0 to 4, parallel,
-- opposite and loop arcs included, and a source different from the sink.
data SmallNetwork = SmallNetwork [(Vertex, Vertex, Int)] Vertex Vertex
  deriving (Show)

genNetwork :: Gen SmallNetwork
genNetwork = do
  n <- chooseInt (2, 7)
  vs <- take n <$> shuffle [-10 .. 10]
  arcCount <- chooseInt (0, 3 * n)
  arcList <- vectorOf arcCount ((,,) <$> elements vs <*> elements vs <*> chooseInt (0, 4))
  s <- elements vs
  t <- elements (delete s vs)
  pure (SmallNetwork arcList s t)

instance Arbitrary SmallNetwork where
  arbitrary = genNetwork
  shrink (SmallNetwork arcList s t) = [SmallNetwork as s t | as <- shrinkList (const []) arcList]
