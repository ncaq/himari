{-# LANGUAGE Safe #-}
{-# LANGUAGE NoGeneralizedNewtypeDeriving #-}

-- | Functions for lengths of time that "Data.Time" does not provide.
module Himari.Time
  ( nominalDiffTimeToMicroseconds
  ) where

import Himari.SafePrelude

-- | Convert a length of time to a number of microseconds to wait.
--
-- 'UnliftIO.Concurrent.threadDelay', 'UnliftIO.Timeout.timeout',
-- and the retry policies of "UnliftIO.Retry"
-- take a length of time as an 'Int' of microseconds.
-- This function lets you write the length in seconds as a 'NominalDiffTime' literal,
-- such as @60@ or @0.05@,
-- instead of writing a number of microseconds with many digits.
--
-- Since the result is meant to be passed to those functions,
-- it is not an exact conversion of every 'NominalDiffTime':
--
-- * Fractions finer than a microsecond are rounded up,
--   so that the length to wait is never shorter than the given length.
--   Any positive length results in at least @1@.
--
-- * Negative lengths result in @0@.
--   'UnliftIO.Timeout.timeout' runs the action without any time limit
--   when it is given a negative 'Int',
--   which is not what a length computed from an already passed deadline means.
--   With @0@, 'UnliftIO.Timeout.timeout' gives up immediately
--   and 'UnliftIO.Concurrent.threadDelay' does not wait.
--
-- * Lengths too long for 'Int' result in 'maxBound',
--   the longest wait that an 'Int' of microseconds can express,
--   instead of overflowing into a wrong value.
--   It is about 292,000 years for a 64-bit 'Int',
--   but only about 35 minutes for a 32-bit 'Int'.
--
-- As a result the function never throws, and its result is in the range from @0@ to 'maxBound'.
-- It is @0@ exactly when the given length is @0@ or negative.
--
-- >>> nominalDiffTimeToMicroseconds 1.5
-- 1500000
-- >>> nominalDiffTimeToMicroseconds 0.05
-- 50000
-- >>> nominalDiffTimeToMicroseconds 0.0000001
-- 1
-- >>> nominalDiffTimeToMicroseconds 0
-- 0
-- >>> nominalDiffTimeToMicroseconds (-1)
-- 0
-- >>> nominalDiffTimeToMicroseconds 1e30 == maxBound
-- True
--
-- A retry policy that starts with an interval of 50 milliseconds,
-- waits at most 10 seconds at a time,
-- and gives up after waiting 60 seconds in total:
--
-- > policy :: (MonadIO m) => RetryPolicyM m
-- > policy =
-- >   limitRetriesByCumulativeDelay (nominalDiffTimeToMicroseconds 60)
-- >     . capDelay (nominalDiffTimeToMicroseconds 10)
-- >     $ fullJitterBackoff (nominalDiffTimeToMicroseconds 0.05)
--
-- Waiting for a fixed length of time.
-- Prefer a retry policy or a synchronization variable such as 'UnliftIO.STM.TMVar'
-- when you are waiting for something to happen:
--
-- > threadDelay (nominalDiffTimeToMicroseconds 0.5)
--
-- Giving up an action at a deadline.
-- When the deadline has already passed, 'UnliftIO.Timeout.timeout' gives up immediately
-- instead of running the action without any time limit:
--
-- > now <- liftIO getCurrentTime
-- > result <- timeout (nominalDiffTimeToMicroseconds (diffUTCTime deadline now)) action
--
-- A 'DiffTime' can be converted with 'realToFrac' first.
nominalDiffTimeToMicroseconds :: NominalDiffTime -> Int
nominalDiffTimeToMicroseconds duration =
  -- 'NominalDiffTime' counts picoseconds,
  -- so multiplying it by 1,000,000 is exact and 'ceiling' rounds up only the fraction.
  fromInteger (clamp (0, toInteger (maxBound :: Int)) (ceiling (duration * 1_000_000)))
