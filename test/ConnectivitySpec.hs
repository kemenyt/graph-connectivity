module ConnectivitySpec (spec) where

import Control.Monad (forM_)
import qualified Data.Map.Strict as Map
import Data.Maybe (mapMaybe)
import Test.Hspec
import Test.Hspec.QuickCheck (modifyMaxSuccess, prop)
import Test.QuickCheck

import BruteForce
import Data.Graph.Connectivity
import Gen
import Graphs

-- (vertex connectivity, edge connectivity)
connectivity :: Graph -> (Int, Int)
connectivity g = (vertexConnectivity g, edgeConnectivity g)

-- The least of the local connectivities over all pairs: the 2018 version's
-- definition, to check that trying fewer pairs loses nothing.
leastOverAllPairs :: (Graph -> Vertex -> Vertex -> Maybe Int) -> Graph -> Int
leastOverAllPairs local g = case mapMaybe (uncurry (local g)) [(s, t) | s <- vs, t <- vs, s < t] of
  [] -> 0
  x : xs -> foldl' min x xs
 where
  vs = vertices g

-- For all random graphs with at most n vertices.
forGraphs :: Testable p => Int -> (Graph -> p) -> Property
forGraphs n = forAllShrink (genGraph n) shrinkGraph

spec :: Spec
spec = do
  describe "the examples of the 2018 version" $ do
    it "a path: 1 and 1" $
      connectivity (fromEdges [(1, 2), (2, 3), (3, 4)]) `shouldBe` (1, 1)
    it "a cycle: 2 and 2" $
      connectivity (fromEdges [(1, 2), (2, 3), (3, 4), (4, 1)]) `shouldBe` (2, 2)
    it "K_4: 3 and 3" $
      connectivity (fromEdges [(1, 2), (1, 3), (1, 4), (2, 3), (2, 4), (3, 4)]) `shouldBe` (3, 3)
    it "two K_4 sharing a vertex: 1 and 3" $
      connectivity twoK4SharingAVertex `shouldBe` (1, 3)
    it "a disconnected graph: 0 and 0" $
      connectivity (fromEdges [(1, 2), (3, 4)]) `shouldBe` (0, 0)

  describe "classic graphs" $ do
    it "the graph with no vertices: 0 and 0, minimum degree 0" $ do
      connectivity (fromEdges []) `shouldBe` (0, 0)
      minimumDegree (fromEdges []) `shouldBe` 0
    it "a single vertex: 0 and 0" $
      connectivity (mkGraph [1] []) `shouldBe` (0, 0)
    it "two isolated vertices: 0 and 0" $
      connectivity (mkGraph [1, 2] []) `shouldBe` (0, 0)
    it "K_2: 1 and 1" $
      connectivity (fromEdges [(1, 2)]) `shouldBe` (1, 1)
    forM_ [2 .. 9] $ \n ->
      it ("the path P_" ++ show n ++ ": 1 and 1") $ connectivity (path n) `shouldBe` (1, 1)
    forM_ [3 .. 9] $ \n ->
      it ("the cycle C_" ++ show n ++ ": 2 and 2") $ connectivity (cycleGraph n) `shouldBe` (2, 2)
    forM_ [1 .. 8] $ \n ->
      it ("K_" ++ show n ++ ": n-1 and n-1") $ connectivity (complete n) `shouldBe` (n - 1, n - 1)
    forM_ [(m, n) | m <- [1 .. 4], n <- [m .. 5]] $ \(m, n) ->
      it ("K_" ++ show m ++ "," ++ show n ++ ": m and m") $
        connectivity (completeBipartite m n) `shouldBe` (m, m)
    it "the Petersen graph: 3 and 3" $
      connectivity petersen `shouldBe` (3, 3)
    forM_ [0 .. 5] $ \d ->
      it ("the hypercube Q_" ++ show d ++ ": d and d") $ connectivity (hypercube d) `shouldBe` (d, d)
    it "two K_4 joined by a bridge: 1 and 1" $
      connectivity barbell `shouldBe` (1, 1)
    it "two K_4 joined by two edges at one vertex: kappa 1 < lambda 2 < delta 3" $ do
      connectivity whitneyStrict `shouldBe` (1, 2)
      minimumDegree whitneyStrict `shouldBe` 3
    it "a triangle and an isolated vertex: 0 and 0" $
      connectivity (mkGraph [4] [(1, 2), (2, 3), (3, 1)]) `shouldBe` (0, 0)

  describe "regressions of the 2018 version" $ do
    it "a triangle through the vertex 0 (looped forever): 2 and 2" $
      connectivity (fromEdges [(0, 1), (1, 2), (2, 0)]) `shouldBe` (2, 2)
    it "K_2 on 0 and 1 (vertex connectivity 0): 1 and 1" $
      connectivity (fromEdges [(0, 1)]) `shouldBe` (1, 1)
    it "a triangle through -1 and 1 (vertex connectivity 0): 2 and 2" $
      connectivity (fromEdges [(-1, 1), (1, 2), (2, -1)]) `shouldBe` (2, 2)
    it "a loop keeps its vertex (was dropped): 0 and 0" $
      connectivity (fromEdges [(1, 1), (2, 3)]) `shouldBe` (0, 0)

  describe "graph construction" $ do
    it "drops loops and repeated edges, keeps a loop's vertex" $ do
      let g = fromEdges [(1, 2), (2, 3), (3, 2), (3, 3), (4, 4)]
      vertices g `shouldBe` [1, 2, 3, 4]
      edges g `shouldBe` [(1, 2), (2, 3)]
      show g `shouldBe` "mkGraph [1,2,3,4] [(1,2),(2,3)]"
    it "keeps isolated vertices" $
      show (mkGraph [5] [(1, 2)]) `shouldBe` "mkGraph [1,2,5] [(1,2)]"

  describe "local connectivity" $ do
    it "counts the paths between opposite vertices of a 4-cycle" $ do
      localVertexConnectivity (cycleGraph 4) 1 3 `shouldBe` Just 2
      localEdgeConnectivity (cycleGraph 4) 1 3 `shouldBe` Just 2
    it "counts the edge between adjacent vertices as one of the paths" $
      localVertexConnectivity (complete 5) 1 2 `shouldBe` Just 4
    it "is Nothing for a vertex and itself, or a vertex not in the graph" $ do
      localVertexConnectivity petersen 1 1 `shouldBe` Nothing
      localEdgeConnectivity petersen 1 1 `shouldBe` Nothing
      localVertexConnectivity petersen 1 42 `shouldBe` Nothing
      localEdgeConnectivity petersen 42 1 `shouldBe` Nothing

  describe "properties on random graphs" $ modifyMaxSuccess (const 1000) $ do
    prop "vertex connectivity: agrees with removing vertex subsets (n <= 8)" $
      forGraphs 8 $ \g ->
        let k = vertexConnectivity g
         in tabulate "kappa" [show k] (k === bruteVertexConnectivity g)
    prop "edge connectivity: agrees with removing edge subsets (n <= 7)" $
      forGraphs 7 $ \g ->
        let l = edgeConnectivity g
         in tabulate "lambda" [show l] (l === bruteEdgeConnectivity g)
    prop "Whitney: kappa <= lambda <= delta (n <= 12)" $
      forGraphs 12 $ \g ->
        let (k, l) = connectivity g
         in counterexample (show (k, l, minimumDegree g)) (k <= l && l <= minimumDegree g)
    prop "vertex connectivity: the least local one over all pairs (n <= 10)" $
      forGraphs 10 $ \g -> vertexConnectivity g === leastOverAllPairs localVertexConnectivity g
    prop "edge connectivity: the least local one over all pairs (n <= 10)" $
      forGraphs 10 $ \g -> edgeConnectivity g === leastOverAllPairs localEdgeConnectivity g
    prop "local connectivities: Menger, against brute-force separators (n <= 7)" $
      forGraphs 7 $ \g -> case vertices g of
        vs@(_ : _ : _) -> forAll (twoOf vs) $ \(s, t) ->
          localEdgeConnectivity g s t === Just (bruteLocalEdgeCut g s t)
            .&&. localVertexConnectivity g s t
              === Just
                ( if (min s t, max s t) `elem` edges g
                    then 1 + bruteLocalVertexSeparator (withoutEdge (s, t) g) s t
                    else bruteLocalVertexSeparator g s t
                )
        _ -> property True
    prop "invariant under relabelling the vertices (n <= 10)" $
      forGraphs 10 $ \g -> forAll (shuffle [-1000 .. 1000]) $ \fresh ->
        let rename = Map.fromList (zip (vertices g) fresh)
            relabel v = Map.findWithDefault v v rename
            g' = mkGraph (map relabel (vertices g)) [(relabel u, relabel v) | (u, v) <- edges g]
         in connectivity g' === connectivity g
    prop "invariant under edge order, direction, repeats and loops (n <= 10)" $
      forGraphs 10 $ \g -> forAll (scrambled g) $ \es ->
        let g' = mkGraph (vertices g) es in g' === g .&&. connectivity g' === connectivity g

-- Two distinct elements of a list with at least two.
twoOf :: [Vertex] -> Gen (Vertex, Vertex)
twoOf vs = do
  s <- elements vs
  t <- elements (filter (/= s) vs)
  pure (s, t)

-- The graph without one edge.
withoutEdge :: (Vertex, Vertex) -> Graph -> Graph
withoutEdge (s, t) g = mkGraph (vertices g) [e | e <- edges g, e /= (min s t, max s t)]

-- The edges of a graph shuffled, some reversed, some repeated, with loops added.
scrambled :: Graph -> Gen [(Vertex, Vertex)]
scrambled g = do
  copies <- traverse (\e -> (`replicate` e) <$> chooseInt (1, 3)) (edges g)
  flipped <- traverse (\(u, v) -> elements [(u, v), (v, u)]) (concat copies)
  loops <- sublistOf [(v, v) | v <- vertices g]
  shuffle (flipped ++ loops)
