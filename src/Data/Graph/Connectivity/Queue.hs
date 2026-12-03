-- |
-- Module      : Data.Graph.Connectivity.Queue
-- Description : A first-in, first-out queue made of two lists
--
-- The queue of active vertices in the FIFO push–relabel algorithm
-- ("Data.Graph.Connectivity.MaxFlow").
--
-- A queue is a pair of lists: the /inbox/, where 'push' conses new elements
-- (so it holds the back of the queue, newest first), and the /outbox/, from
-- which 'pop' takes them (the front of the queue, oldest first). When the
-- outbox runs out, 'pop' reverses the inbox into it.
--
-- __Cost.__ 'push' is \(O(1)\). 'pop' is \(O(1)\) unless it reverses the inbox,
-- which costs one step per element moved; every element is moved at most once,
-- so any sequence of \(k\) operations starting from 'empty' costs \(O(k)\):
-- \(O(1)\) amortized per operation. The amortized bound assumes the queue is
-- used single-threadedly, each version passed on to the next operation and
-- never reused, as the push–relabel loop does. Popping the same old version
-- of a queue again and again can repeat an expensive reversal each time
-- (Okasaki, /Purely Functional Data Structures/, 1998, chapter 5).
module Data.Graph.Connectivity.Queue
  ( Queue
  , empty
  , fromList
  , push
  , pop
  , toList
  ) where

-- | A first-in, first-out queue.
data Queue a = Queue
  { inbox  :: [a]
    -- ^ The back of the queue, newest element first.
  , outbox :: [a]
    -- ^ The front of the queue, oldest element first.
  }

-- | Two queues are equal when they hold the same elements in the same order,
-- however those are split between the inbox and the outbox.
instance Eq a => Eq (Queue a) where
  q == r = toList q == toList r

instance Show a => Show (Queue a) where
  showsPrec d q = showParen (d > 10) $ showString "fromList " . shows (toList q)

-- | The empty queue.
empty :: Queue a
empty = Queue [] []

-- | A queue holding the elements of the list, its head at the front. \(O(1)\).
fromList :: [a] -> Queue a
fromList = Queue []

-- | Enqueue an element at the back. \(O(1)\).
push :: a -> Queue a -> Queue a
push e (Queue inb out) = Queue (e : inb) out

-- | The front element and the rest of the queue, or 'Nothing' if the queue is
-- empty. \(O(1)\) amortized.
pop :: Queue a -> Maybe (a, Queue a)
pop (Queue inb (e : out)) = Just (e, Queue inb out)
-- If the outbox is empty, move everything from the inbox to the outbox.
pop (Queue inb []) = case reverse inb of
  []      -> Nothing
  e : out -> Just (e, Queue [] out)

-- | The elements from front to back. \(O(n)\).
toList :: Queue a -> [a]
toList q = outbox q ++ reverse (inbox q)
