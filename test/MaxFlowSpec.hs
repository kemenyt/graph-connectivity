module MaxFlowSpec (spec) where

import qualified Data.Map.Strict as Map
import Test.Hspec
import Test.Hspec.QuickCheck (modifyMaxSuccess, prop)
import Test.QuickCheck

import BruteForce (bruteMinCut)
import Data.Graph.Connectivity.MaxFlow
import Gen (SmallNetwork (..))

-- The worked example of the README: s = 1, a = 2, b = 3, t = 4.
readmeExample :: Network
readmeExample = network [(1, 2, 2), (1, 3, 1), (2, 3, 1), (2, 4, 1), (3, 4, 1)]

-- Whether the flow respects the capacities and conserves flow at every vertex
-- but the source and the sink, and whether its value is what leaves the source
-- and enters the sink.
isFeasible :: Network -> Vertex -> Vertex -> Flow -> Bool
isFeasible net s t (Flow value onArcs) =
  all fits (Map.toList onArcs) && all conserves inner && balance t == value && balance s == negate value
 where
  cap = Map.fromList [((u, v), c) | (u, v, c) <- arcs net]
  fits (a, f) = f > 0 && f <= Map.findWithDefault 0 a cap
  balance x =
    sum [f | ((_, v), f) <- Map.toList onArcs, v == x]
      - sum [f | ((u, _), f) <- Map.toList onArcs, u == x]
  inner = [x | x <- Map.keys (Map.fromList [(v, ()) | ((u, w), _) <- Map.toList cap, v <- [u, w]]), x /= s, x /= t]
  conserves x = balance x == 0

spec :: Spec
spec = do
  describe "network" $ do
    it "adds up parallel arcs and drops loops and non-positive capacities" $
      arcs (network [(1, 2, 1), (1, 2, 2), (3, 3, 5), (2, 1, 0), (2, 3, -1)]) `shouldBe` [(1, 2, 3)]

  describe "maxFlow" $ do
    it "ends the README's worked example where the README says" $ do
      -- b's unit from s goes back to s; a's two units leave by a -> t and a -> b -> t.
      let flow = maxFlow readmeExample 1 4
      flowValue flow `shouldBe` 2
      flowOnArcs flow `shouldBe` Map.fromList [((1, 2), 2), ((2, 3), 1), ((2, 4), 1), ((3, 4), 1)]
    it "is 0 from a vertex to itself" $
      flowValue (maxFlow readmeExample 1 1) `shouldBe` 0
    it "is 0 from or to a vertex outside the network" $ do
      flowValue (maxFlow readmeExample 9 4) `shouldBe` 0
      flowValue (maxFlow readmeExample 1 9) `shouldBe` 0
    it "is 0 when no path leads from the source to the sink" $
      flowValue (maxFlow readmeExample 4 1) `shouldBe` 0
    it "is limited by the narrowest arc of a path" $
      flowValue (maxFlow (network [(1, 2, 5), (2, 3, 2), (3, 4, 7)]) 1 4) `shouldBe` 2
    it "adds up parallel paths" $
      flowValue (maxFlow (network [(1, 2, 3), (2, 4, 3), (1, 3, 4), (3, 4, 4)]) 1 4) `shouldBe` 7
    it "returns excess to the source when the sink cannot take it" $
      maxFlow (network [(1, 2, 5), (2, 3, 1)]) 1 3 `shouldBe` Flow 1 (Map.fromList [((1, 2), 1), ((2, 3), 1)])
    it "uses opposite arcs as two arcs" $
      flowValue (maxFlow (network [(1, 2, 1), (2, 1, 1), (2, 3, 1), (3, 2, 1), (1, 3, 1)]) 1 3) `shouldBe` 2

  modifyMaxSuccess (const 2000) $ do
    prop "returns a feasible flow" $ \(SmallNetwork arcList s t) ->
      let net = network arcList in isFeasible net s t (maxFlow net s t)
    prop "has the value of a minimum cut (max-flow min-cut), found by brute force" $
      \(SmallNetwork arcList s t) -> flowValue (maxFlow (network arcList) s t) === bruteMinCut arcList s t
