{-# LANGUAGE Safe #-}
{-# LANGUAGE NoGeneralizedNewtypeDeriving #-}

-- The alias of the re-exported modules is `Export` like the other modules of himari,
-- not `L` that hlint requires for users of these modules.
{- HLINT ignore "Avoid restricted alias" -}

-- | "Data.List" and "Data.Containers.ListUtils" re-exports,
-- hiding symbols that conflict with "Control.Lens".
-- The 'Control.Lens.uncons' and 'Control.Lens.unsnoc' of "Control.Lens" are more general,
-- so they take priority over the ones of "Data.List".
module Himari.Prelude.List
  ( module Export
  ) where

import Data.Containers.ListUtils as Export
import Data.List as Export hiding (uncons, unsnoc)
