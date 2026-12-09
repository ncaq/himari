-- | "System.Process.Typed" re-exports.
--
-- @setEnv@ is the one of "System.Process.Typed",
-- which sets the environment variables of a child process.
-- @setEnv@ of "UnliftIO.Environment" is hidden by "Himari.Prelude.Environment".
module Himari.Prelude.Process
  ( module Export
  ) where

import System.Process.Typed as Export
