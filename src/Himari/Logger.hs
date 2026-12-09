{-# LANGUAGE Safe #-}
{-# LANGUAGE NoGeneralizedNewtypeDeriving #-}

-- | Logger utilities for Himari.
module Himari.Logger
  ( HasLogAction (..)
  , LogAction
  , defaultMonadLoggerLog
  , defaultLogAction
  , discardLogAction
  , reportExitFailure
  ) where

import Data.Text qualified as T
import Himari.Env
import Himari.SafePrelude
import System.Exit (ExitCode (..))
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
defaultLogAction :: LogAction
defaultLogAction = defaultOutput stderr

-- | ログを一切出力せず破棄するログ出力。
-- テストなどで実際のターミナルにログを出力したくない場合に使えます。
discardLogAction :: LogAction
discardLogAction _loc _src _level _msg = pure ()

-- | 想定している失敗の例外を'displayException'でエラーのログに出して、
-- @'ExitFailure' 1@を投げます。
--
-- コマンドの出口で'UnliftIO.Exception.handle'などに渡して、
-- 想定している失敗を終了コードに変えるために使います。
-- 投げた'ExitFailure'を誰も捕まえなければ、
-- GHCのランタイムはそれ以上何も出力せずに終了コード1でプロセスを終了します。
--
-- 最初の型引数は例外の型なので、
-- 扱う例外の型を型適用で指定できます。
-- 複数の例外の型を扱う時は、
-- 型ごとに'UnliftIO.Exception.handle'を重ねます。
--
-- > run :: (MonadLogger m, MonadThrow m, MonadUnliftIO m) => m ()
-- > run =
-- >   handle (reportExitFailure @ConfigFailure)
-- >     . handle (reportExitFailure @ApiFailure)
-- >     $ do
-- >       ...
--
-- 型には'SomeException'ではなく、
-- 想定している失敗の型を指定してください。
-- 'SomeException'を指定すると想定していない例外まで終了コード1に変えてしまいます。
-- 内側で投げられた'ExitCode'も捕まえるので、
-- 内側で指定した終了コードも1に変わってしまいます。
reportExitFailure :: forall e m a. (Exception e, MonadLogger m, MonadThrow m) => e -> m a
reportExitFailure failure = do
  logErrorN (T.pack (displayException failure))
  throwM (ExitFailure 1)
