module Main (main) where

import Test.Hspec

import qualified ConnectivitySpec
import qualified MaxFlowSpec
import qualified QueueSpec

main :: IO ()
main = hspec $ do
  describe "Data.Graph.Connectivity.Queue" QueueSpec.spec
  describe "Data.Graph.Connectivity.MaxFlow" MaxFlowSpec.spec
  describe "Data.Graph.Connectivity" ConnectivitySpec.spec
