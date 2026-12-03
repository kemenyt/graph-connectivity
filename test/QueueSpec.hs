module QueueSpec (spec) where

import Test.Hspec
import Test.Hspec.QuickCheck (prop)
import Test.QuickCheck

import qualified Data.Graph.Connectivity.Queue as Queue

data Op = Push Int | Pop
  deriving (Show)

instance Arbitrary Op where
  arbitrary = frequency [(3, Push <$> arbitrary), (2, pure Pop)]

-- Run the operations on a queue and on a list (the model), collecting what each
-- pop returns.
runQueue :: [Op] -> [Maybe Int]
runQueue = go Queue.empty
 where
  go _ [] = []
  go q (Push x : ops) = go (Queue.push x q) ops
  go q (Pop : ops) = case Queue.pop q of
    Nothing -> Nothing : go q ops
    Just (x, q') -> Just x : go q' ops

runModel :: [Op] -> [Maybe Int]
runModel = go []
 where
  go _ [] = []
  go xs (Push x : ops) = go (xs ++ [x]) ops
  go [] (Pop : ops) = Nothing : go [] ops
  go (x : xs) (Pop : ops) = Just x : go xs ops

spec :: Spec
spec = do
  it "pops nothing from the empty queue" $
    fmap fst (Queue.pop (Queue.empty :: Queue.Queue Int)) `shouldBe` Nothing
  it "pops in the order of the pushes" $
    Queue.toList (foldr Queue.push Queue.empty [3, 2, 1 :: Int]) `shouldBe` [1, 2, 3]
  it "counts queues with the same elements as equal, however they are split" $
    let reversed = snd <$> Queue.pop (Queue.push 3 (Queue.push 2 (Queue.push (1 :: Int) Queue.empty)))
     in reversed `shouldBe` Just (Queue.fromList [2, 3])
  prop "behaves like a list under any sequence of pushes and pops" $ \ops ->
    runQueue ops === runModel ops
