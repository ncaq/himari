-- | Re-exports for case conversion of identifiers.
-- "Text.Casing".
module Himari.Prelude.Casing
  ( module Export
  ) where

-- casing exposes mostly safe pure conversion functions,
-- but @dropPrefix@, @toWords@, and @fromWords@ have names too generic and likely to conflict,
-- so we hide them.
-- The @Identifier@ type is only an intermediate value of the conversions
-- and conflicts with Hakyll's @Identifier@, so we hide it as well.
-- Its field @unIdentifier@ has a specific name, so we keep it.
import Text.Casing as Export hiding (Identifier, dropPrefix, fromWords, toWords)
