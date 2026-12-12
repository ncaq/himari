{-# LANGUAGE Safe #-}
{-# LANGUAGE NoGeneralizedNewtypeDeriving #-}

-- | "System.IO.Error" re-exports, hiding functions fixed to 'IO'.
module Himari.Prelude.IOError
  ( module Export
  ) where

-- We hide 'catchIOError', 'modifyIOError', and 'tryIOError' because they are fixed to 'IO'.
-- 'catchIOError' of "Control.Monad.Catch" is exported instead.
-- Use 'tryIO' of "UnliftIO" re-exported by "Himari.Prelude" instead of 'tryIOError'.
-- 'modifyIOError' has no alternative, so import it from "System.IO.Error" explicitly if needed.
-- 'ioError' is also fixed to 'IO', but "Prelude" exports the same entity,
-- so hiding it here has no effect.
import System.IO.Error as Export hiding (catchIOError, modifyIOError, tryIOError)
