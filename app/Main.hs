-- | @graph-connectivity [FILE]@: read a graph as an edge list from FILE, or
-- from standard input if FILE is missing or @-@, and print its vertex and edge
-- connectivity.
module Main (main) where

import Control.Exception (IOException, displayException, try)
import System.Environment (getArgs)
import System.Exit (ExitCode (..), exitWith)
import System.IO (hPutStr, hPutStrLn, stderr)
import Text.Read (readMaybe)

import Data.Graph.Connectivity

usage :: String
usage =
  unlines
    [ "Usage: graph-connectivity [FILE]"
    , ""
    , "Reads an undirected graph from FILE, or from standard input if FILE is"
    , "missing or -, and prints its vertex and edge connectivity."
    , ""
    , "One edge per line, as two integers: \"1 2\". A line with one integer is a"
    , "vertex, which may have no edges. Blank lines and anything after # are"
    , "ignored; loops and repeated edges are dropped."
    ]

main :: IO ()
main = do
  args <- getArgs
  case args of
    [a] | a `elem` ["-h", "--help"] -> putStr usage
    [] -> run "<stdin>" =<< getContents
    ["-"] -> run "<stdin>" =<< getContents
    -- An unknown option, not a file: a file named so can be given as ./-x.
    [('-' : _)] -> hPutStr stderr usage >> exitWith (ExitFailure 2)
    [path] -> either cannotRead (run path) =<< try (readFile path)
    _ -> hPutStr stderr usage >> exitWith (ExitFailure 2)

-- One line, instead of the uncaught exception's backtrace.
cannotRead :: IOException -> IO ()
cannotRead e = do
  hPutStrLn stderr ("graph-connectivity: " ++ displayException e)
  exitWith (ExitFailure 1)

run :: FilePath -> String -> IO ()
run name input = case parseGraph input of
  Left err -> do
    hPutStrLn stderr (name ++ ":" ++ err)
    exitWith (ExitFailure 1)
  Right g ->
    putStr $
      unlines
        [ "vertices:            " ++ show (length (vertices g))
        , "edges:               " ++ show (length (edges g))
        , "minimum degree:      " ++ show (minimumDegree g)
        , "vertex connectivity: " ++ show (vertexConnectivity g)
        , "edge connectivity:   " ++ show (edgeConnectivity g)
        ]

-- | The graph of an edge list, or the first line that is not one.
parseGraph :: String -> Either String Graph
parseGraph input = do
  parsed <- traverse parseLine (zip [1 :: Int ..] (lines input))
  pure (mkGraph [v | Left v <- concat parsed] [e | Right e <- concat parsed])
 where
  parseLine (n, line) = case traverse readMaybe (words (takeWhile (/= '#') line)) of
    Just [] -> Right []
    Just [v] -> Right [Left v]
    Just [u, v] -> Right [Right (u, v)]
    _ -> Left (show n ++ ": expected one or two integers, found " ++ show line)
