{-# LANGUAGE Safe #-}
{-# LANGUAGE NoGeneralizedNewtypeDeriving #-}

-- | Logger utilities for Himari.
module Himari.Logger
  ( HasLogAction (..)
  , LogAction
  , defaultMonadLoggerLog
  , defaultLogAction
  , discardLogAction
  , logActionWithMinLevel
  ) where

import Himari.Env
import Himari.SafePrelude
import System.IO (stderr)

-- | ログ出力を行う能力があることを検査するための型クラス。
-- lensと互換性を持たせているので適切にフィールド名を設定して、
-- Template Haskellで生成すれば自動で実装されます。
class HasLogAction s a | s -> a where
  logAction :: Lens' s a

-- | ログ出力を行う関数の型。
-- 出力をカスタムしたい場合、このシグネチャに合わせた関数を作成するとやりやすい。
type LogAction = Loc -> LogSource -> LogLevel -> LogStr -> IO ()

-- | "MonadLogger".'monadLoggerLog'に渡せるデフォルトの実装。
defaultMonadLoggerLog
  :: (HasLogAction env LogAction, ToLogStr msg)
  => Loc -> LogSource -> LogLevel -> msg -> Himari env ()
defaultMonadLoggerLog loc src level msg = do
  logAction' <- view logAction
  liftIO . logAction' loc src level $ toLogStr msg

-- | デフォルトのログ出力。
-- 標準エラー出力にログを出力します。
-- レベルによる絞り込みは行わず、Debugを含む全てのレベルのログを出力します。
-- Info以上のログだけを出力したい場合は、
-- `logActionWithMinLevel`と組み合わせてください。
defaultLogAction :: LogAction
defaultLogAction = defaultOutput stderr

-- | ログを一切出力せず破棄するログ出力。
-- テストなどで実際のターミナルにログを出力したくない場合に使えます。
discardLogAction :: LogAction
discardLogAction _loc _src _level _msg = pure ()

-- | 指定したレベル以上のログだけを出力する`LogAction`に変換します。
-- 指定したレベル未満のログは捨てます。
--
-- `LogLevel`は`LevelDebug`、`LevelInfo`、`LevelWarn`、`LevelError`、`LevelOther`の順に大きくなります。
-- 例えば`LevelInfo`を指定するとDebugのログだけを捨てます。
-- `LevelOther`のログは`LevelError`よりも大きいので、
-- `LevelOther`以外のレベルを指定した場合は常に出力します。
--
-- 環境変数などでDebugのログを出すかを切り替えたい場合は、
-- 以下のように実行ファイルの入口で`runSimpleEnvWith`に渡してください。
--
-- > main :: IO ()
-- > main = do
-- >   debug <- isJust <$> lookupEnv "FOO_DEBUG"
-- >   let minLevel = if debug then LevelDebug else LevelInfo
-- >   runSimpleEnvWith (logActionWithMinLevel minLevel defaultLogAction) app
logActionWithMinLevel
  :: LogLevel
  -- ^ 出力するログの最小のレベル。
  -> LogAction
  -- ^ 絞り込んだ後のログを渡す出力先。
  -> LogAction
logActionWithMinLevel minLevel logAction' loc src level msg =
  when (level >= minLevel) $ logAction' loc src level msg
