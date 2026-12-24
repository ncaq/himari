{-# LANGUAGE Safe #-}
{-# LANGUAGE NoGeneralizedNewtypeDeriving #-}

-- | Subset of "Himari.Prelude" that can be imported under Safe Haskell.
-- Re-exported by "Himari.Prelude" so most users do not need to import this directly.
module Himari.SafePrelude
  ( module Export
  ) where

import Control.Applicative as Export
import Control.DeepSeq as Export
import Control.Monad as Export
import Control.Monad.Cont as Export
import Control.Monad.Logger as Export
import Control.Monad.Reader as Export
import Control.Monad.ST as Export
import Control.Monad.State.Strict as Export
import Control.Monad.Writer.CPS as Export
import Data.Bifoldable as Export
import Data.Bitraversable as Export
import Data.Bool as Export
import Data.Complex as Export
import Data.Convertible as Export
import Data.Default as Export
import Data.Either as Export
import Data.Eq as Export
import Data.Fixed as Export
import Data.Foldable as Export
import Data.Function as Export
import Data.Functor.Compose as Export
import Data.Hashable as Export
import Data.Int as Export
import Data.Kind as Export
import Data.Maybe as Export
import Data.Ord as Export
import Data.Proxy as Export
import Data.Ratio as Export
import Data.String as Export
import Data.Time as Export
import Data.Time.Calendar.Easter as Export
import Data.Time.Calendar.Julian as Export
import Data.Time.Calendar.Month as Export
import Data.Time.Calendar.MonthDay as Export
import Data.Time.Calendar.OrdinalDate as Export
import Data.Time.Calendar.Quarter as Export
import Data.Time.Calendar.WeekDate as Export
import Data.Time.Clock.POSIX as Export
import Data.Time.Clock.System as Export
import Data.Time.Clock.TAI as Export
import Data.Time.Format.ISO8601 as Export
import Data.Traversable as Export
import Data.Tuple as Export
import Data.Void as Export
import Data.Word as Export
import GHC.Stack as Export
import Himari.Prelude.Arrow as Export
import Himari.Prelude.Catch as Export
import Himari.Prelude.Category as Export
import Himari.Prelude.Data as Export
import Himari.Prelude.FilePath as Export
import Himari.Prelude.Generics as Export
import Himari.Prelude.IOError as Export
import Himari.Prelude.Lens as Export
import Himari.Prelude.Monoid as Export
import Himari.Prelude.Safe as Export
import Himari.Prelude.StandardPrelude as Export

-- The functions of "Himari.Prelude.TextIO" are fixed to 'IO' like those of "System.Exit" below,
-- but our dependencies have no alternative for them.
-- Most of them take the place of the 'String' IO functions of "Prelude",
-- which are fixed to 'IO' too.
import Himari.Prelude.TextIO as Export
import Himari.Prelude.Type as Export
import Numeric as Export
import Numeric.Natural as Export

-- We want to hide functions fixed to 'IO' as much as possible.
-- The functions of "System.Exit" are an exception.
-- They are all fixed to 'IO', but our dependencies have no alternative for them,
-- so we re-export them as they are.
import System.Exit as Export
import Text.Pretty.Simple as Export
import Text.Show as Export
import UnliftIO.Environment as Export
