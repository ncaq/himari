{-# LANGUAGE Safe #-}
{-# LANGUAGE NoGeneralizedNewtypeDeriving #-}

-- | "UnliftIO.Environment" re-exports, hiding symbols that conflict with "System.Process.Typed".
--
-- @setEnv@ is hidden in favor of @setEnv@ of "System.Process.Typed",
-- which sets the environment variables of a child process
-- instead of rewriting those of the whole current process.
-- To rewrite the environment variables of the current process,
-- import "UnliftIO.Environment" qualified and call @UnliftIO.Environment.setEnv@.
module Himari.Prelude.Environment
  ( module Export
  ) where

import UnliftIO.Environment as Export hiding (setEnv)
