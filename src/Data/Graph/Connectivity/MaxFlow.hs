{-# LANGUAGE BangPatterns #-}

-- |
-- Module      : Data.Graph.Connectivity.MaxFlow
-- Description : Maximum flow by FIFO push–relabel (Goldberg and Tarjan)
--
-- Maximum flows in directed networks with integer capacities, by the
-- push–relabel method of Goldberg and Tarjan with the first-in, first-out
-- selection rule (/A new approach to the maximum-flow problem/, J. ACM 35(4),
-- 1988).
--
-- The algorithm keeps a /preflow/: an assignment of flow to the arcs that
-- respects the capacities but lets a vertex receive more than it sends. A
-- vertex other than the source and the sink whose inflow exceeds its outflow
-- is /active/. Every vertex has a /height/; the source starts at the number of
-- vertices, every other vertex at 0, and all the source's arcs are saturated.
-- Then, while some vertex is active:
--
-- * __push__ moves \(\min(e(u), r(u,v))\) units of the excess \(e(u)\) of an
--   active vertex \(u\) along a residual arc \((u,v)\) that goes one level down,
--   \(h(u) = h(v) + 1\);
-- * __relabel__ lifts an active vertex with no such arc to one more than the
--   lowest end of its residual arcs.
--
-- The active vertices wait in a 'Queue'. The vertex at its front is
-- /discharged/: it pushes along its arcs, in order, until its excess is gone,
-- or it runs out of arcs, is relabelled and goes to the back of the queue.
-- Vertices that become active go to the back as they do. When the queue is
-- empty the preflow is a flow, and a maximum one: no path of residual arcs
-- leads from the source, at height \(n\), down to the sink, at height 0.
-- Goldberg and Tarjan bound the number of operations by \(O(n^3)\) for \(n\)
-- vertices.
--
-- One heuristic is added, the /gap/ rule of Cherkassky and Goldberg (1997):
-- when a relabel leaves no vertex at some height \(g < n\), every vertex
-- between \(g\) and \(n\) is lifted to \(n\) at once, since none of them can
-- reach the sink any more. Excess that cannot reach the sink then goes back to
-- the source without climbing to \(n\) one relabel at a time.
--
-- Here the residual capacities, the excesses, the heights and each vertex's
-- current arc live in persistent maps ("Data.Map.Strict"), so each step costs
-- \(O(\log n)\) more than it would with arrays.
module Data.Graph.Connectivity.MaxFlow
  ( -- * Networks
    Vertex
  , Network
  , network
  , arcs
    -- * Maximum flow
  , Flow (..)
  , maxFlow
  ) where

import Data.Map.Strict (Map)
import qualified Data.Map.Strict as Map
import qualified Data.Set as Set

import Data.Graph.Connectivity.Queue (Queue)
import qualified Data.Graph.Connectivity.Queue as Queue

-- | Vertices are integers.
type Vertex = Int

-- | A directed network: a finite set of arcs, each with a positive integer
-- capacity.
data Network = Network
  { capacity   :: !(Map (Vertex, Vertex) Int)
    -- ^ \(c(u,v) > 0\) for every arc \((u,v)\).
  , neighbours :: !(Map Vertex [Vertex])
    -- ^ For every vertex \(u\), the vertices \(v\) with an arc \((u,v)\) or
    -- \((v,u)\), in increasing order: the arcs of the residual network that
    -- leave \(u\) can only go there.
  }
  deriving (Eq)

instance Show Network where
  showsPrec d n = showParen (d > 10) $ showString "network " . shows (arcs n)

-- | The network with the given arcs @(u, v, c)@ from @u@ to @v@ of capacity
-- @c@. Parallel arcs add up their capacities; loops and arcs whose capacity is
-- not positive are left out.
network :: [(Vertex, Vertex, Int)] -> Network
network list = Network cap nbrs
 where
  cap = Map.fromListWith (+) [((u, v), c) | (u, v, c) <- list, u /= v, c > 0]
  nbrs =
    Map.map Set.toAscList $
      Map.fromListWith
        Set.union
        (concat [[(u, Set.singleton v), (v, Set.singleton u)] | (u, v) <- Map.keys cap])

-- | The arcs @(u, v, c)@ of the network, in increasing order of @(u, v)@, with
-- the capacities of parallel arcs added up.
arcs :: Network -> [(Vertex, Vertex, Int)]
arcs n = [(u, v, c) | ((u, v), c) <- Map.toAscList (capacity n)]

-- | A flow from a source to a sink.
data Flow = Flow
  { flowValue  :: !Int
    -- ^ The value of the flow: what enters the sink, net of what leaves it.
  , flowOnArcs :: !(Map (Vertex, Vertex) Int)
    -- ^ The flow on every arc that carries some; arcs not in the map carry
    -- none. Of two opposite arcs, at most one carries flow.
  }
  deriving (Eq, Show)

-- | A maximum flow from the source to the sink (the first and the second
-- vertex).
--
-- A source or a sink that is not a vertex of the network has no arcs, so the
-- flow is 0. When the source is the sink the result is the empty flow, of
-- value 0, by convention.
maxFlow :: Network -> Vertex -> Vertex -> Flow
maxFlow net s t
  | s == t = Flow 0 Map.empty
  | otherwise = toFlow net t (goldberg net s t (initGoldberg net s t))

-- The state of the algorithm.
data State = State
  { residual :: !(Map (Vertex, Vertex) Int)
    -- ^ The residual capacity \(r(u,v)\) of every pair that has one; absent
    -- pairs have none.
  , excess   :: !(Map Vertex Int)
    -- ^ Inflow minus outflow; absent vertices have 0.
  , height   :: !(Map Vertex Int)
    -- ^ The height labels; absent vertices are at 0.
  , current  :: !(Map Vertex [Vertex])
    -- ^ The current arc of a vertex, as the rest of its neighbour list from
    -- there on; absent vertices start at the beginning of their list.
  , active   :: !(Queue Vertex)
    -- ^ The active vertices, apart from the one being discharged.
  , levels   :: !(Map Int Int)
    -- ^ How many vertices other than the source are at each height below
    -- 'top'; heights with none are absent.
  , top      :: !Int
    -- ^ \(n\), the number of vertices, the source's height.
  }

residualOf :: State -> Vertex -> Vertex -> Int
residualOf st u v = Map.findWithDefault 0 (u, v) (residual st)

excessOf :: State -> Vertex -> Int
excessOf st u = Map.findWithDefault 0 u (excess st)

heightOf :: State -> Vertex -> Int
heightOf st u = Map.findWithDefault 0 u (height st)

neighboursOf :: Network -> Vertex -> [Vertex]
neighboursOf net u = Map.findWithDefault [] u (neighbours net)

-- Performs the initialization of the algorithm:
-- 1) the flow is zero: every residual capacity is the arc's capacity;
-- 2) the source is lifted to height n, the number of vertices;
-- 3) every arc leaving the source is saturated, and its other end enqueued
--    (unless it is the sink).
initGoldberg :: Network -> Vertex -> Vertex -> State
initGoldberg net s t = foldl' saturate start (neighboursOf net s)
 where
  n = Map.size (neighbours net)
  others = Map.size (Map.delete s (neighbours net))
  start =
    State
      { residual = capacity net
      , excess = Map.empty
      , height = Map.singleton s n
      , current = Map.empty
      , active = Queue.empty
      , levels = if others > 0 then Map.singleton 0 others else Map.empty
      , top = n
      }
  saturate st v = case residualOf st s v of
    c | c > 0 -> pushFlow s t s v c st
    _ -> st

-- The main loop: discharge the vertex at the front of the queue until the queue
-- is empty. Then no vertex but the source and the sink has an excess, so the
-- preflow is a flow.
goldberg :: Network -> Vertex -> Vertex -> State -> State
goldberg net s t !st = case Queue.pop (active st) of
  Nothing -> st
  Just (u, q) -> goldberg net s t (discharge net s t u st {active = q})

-- Push from u along its admissible arcs, starting at its current arc, until its
-- excess is gone (u keeps the arc it stopped at as its current arc) or its
-- arcs run out (u is relabelled and goes to the back of the queue).
--
-- An arc skipped as inadmissible stays inadmissible until u is relabelled, so
-- the scan resumes where the last one stopped (Goldberg and Tarjan's current
-- arc), and a vertex's arcs are scanned once per height it takes.
discharge :: Network -> Vertex -> Vertex -> Vertex -> State -> State
discharge net s t u st0 = go (Map.findWithDefault (neighboursOf net u) u (current st0)) st0
 where
  hu = heightOf st0 u
  go [] st = relabel net u st
  go vs@(v : rest) !st
    | r > 0 && hu == heightOf st v + 1 =
        let delta = min eu r
            st' = pushFlow s t u v delta st
         in if eu == delta
              then st' {current = Map.insert u vs (current st')}
              else go rest st'
    | otherwise = go rest st
   where
    r = residualOf st u v
    eu = excessOf st u

-- Move delta units from u to v: the residual capacity of (u,v) goes down and
-- that of (v,u) up. v joins the queue if this makes it active.
pushFlow :: Vertex -> Vertex -> Vertex -> Vertex -> Int -> State -> State
pushFlow s t u v delta st =
  st
    { residual =
        Map.insertWith (+) (v, u) delta $
          Map.insert (u, v) (residualOf st u v - delta) (residual st)
    , excess = Map.insert v (ev + delta) $ Map.insertWith (+) u (negate delta) (excess st)
    , active =
        if v /= s && v /= t && ev <= 0 && ev + delta > 0
          then Queue.push v (active st)
          else active st
    }
 where
  ev = excessOf st v

-- Lift u to one more than the lowest vertex it has a residual arc to, rewind
-- its current arc, and put it at the back of the queue. An active vertex always
-- has a residual arc, the reverse of an arc its excess came in on, so the list
-- of heights is never empty; were it so, u would be dropped rather than loop.
relabel :: Network -> Vertex -> State -> State
relabel net u st = case [heightOf st v | v <- neighboursOf net u, residualOf st u v > 0] of
  [] -> rewound
  h : hs ->
    let h1 = 1 + foldl' min h hs
     in gap h0 $
          rewound
            { height = Map.insert u h1 (height st)
            , levels = enter h1 (leave h0 (levels st))
            , active = Queue.push u (active st)
            }
 where
  h0 = heightOf st u
  rewound = st {current = Map.delete u (current st)}
  enter h
    | h < top st = Map.insertWith (+) h 1
    | otherwise = id
  leave h
    | h < top st = Map.update (\c -> if c > 1 then Just (c - 1) else Nothing) h
    | otherwise = id

-- The gap heuristic (Cherkassky and Goldberg, 1997). If no vertex is left at a
-- height g below n, no vertex above g can reach the sink: a residual path drops
-- at most one level per arc, so it would have to pass through height g. Such
-- vertices can only return their excess to the source, so they are lifted to
-- n at once rather than one relabel at a time. The labels stay valid: a
-- residual arc (u,v) out of a lifted u had h(u) <= h(v) + 1 and h(u) > g, so
-- h(v) > g too, and v was lifted as well or was already at n or above.
gap :: Int -> State -> State
gap g st
  | g < n && Map.notMember g (levels st) =
      st
        { height = foldl' (\m v -> Map.insert v n m) (height st) lifted
        , levels = fst (Map.split g (levels st))
        , current = foldl' (flip Map.delete) (current st) lifted
        }
  | otherwise = st
 where
  n = top st
  lifted = [v | (v, h) <- Map.toList (height st), h > g, h < n]

-- The flow on an arc (u,v) is its capacity less its residual capacity, when
-- that is positive; of two opposite arcs, only one can carry flow this way.
toFlow :: Network -> Vertex -> State -> Flow
toFlow net t st = Flow (excessOf st t) onArcs
 where
  onArcs =
    Map.filter (> 0) $
      Map.mapWithKey (\(u, v) c -> c - residualOf st u v) (capacity net)
