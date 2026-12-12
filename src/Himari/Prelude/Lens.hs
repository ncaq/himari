{-# LANGUAGE Safe #-}
{-# LANGUAGE NoGeneralizedNewtypeDeriving #-}

-- | "Control.Lens" re-exports, hiding common names that conflict with popular libraries.
module Himari.Prelude.Lens
  ( module Export
  ) where

-- @Context@ conflicts with Hakyll's @Context@,
-- and @argument@ conflicts with optparse-applicative's @argument@.
-- Code using lens rarely writes them directly, so we hide them.
-- @Context'@ does not conflict, but it is just a type synonym of @Context@,
-- so we hide it together to avoid exposing a synonym whose definition is hidden.
-- The hidden symbols are still usable via an explicit import of "Control.Lens".
import Control.Lens as Export hiding (Context, Context', argument)
