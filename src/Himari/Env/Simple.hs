{-# LANGUAGE TemplateHaskell #-}
{-# LANGUAGE Trustworthy #-}

-- | 基本的な環境を提供するモジュール。
-- 単純に実行だけをしたい場合、これで十分結果を手に入れられることが多いです。
module Himari.Env.Simple
  ( SimpleEnv
  , runSimpleEnv
  , runSimpleNoLogEnv
  , runSimpleEnvWith
  , mkSimpleEnv
  ) where

import Himari.Env
import Himari.Logger
import Himari.Prelude

-- | シンプルにロガーなどを持って解決するためのコンテキスト。
newtype SimpleEnv = SimpleEnv
  { logAction :: LogAction
  -- ^ ログフレームワークに渡すための関数。
  -- デフォルトではmonad-loggerによってInfo以上のログを標準エラー出力に出力する。
  }
  deriving (Generic)

makeFieldsId ''SimpleEnv

instance MonadLogger (Himari SimpleEnv) where
  monadLoggerLog = defaultMonadLoggerLog

-- | `SimpleEnv`のコンテキストのアクションをデフォルト設定で実行します。
-- デフォルト設定ではInfo以上のログだけを標準エラー出力に出力し、
-- Debugのログは捨てます。
--
-- Debugのログも出力したい場合は、
-- `runSimpleEnvWith`に`defaultLogAction`を渡してください。
--
-- > runSimpleEnvWith defaultLogAction app
--
-- 環境変数などで切り替えたい場合は、
-- `logActionWithMinLevel`に渡すレベルを入口で選んでください。
--
-- > runSimpleEnvWith (logActionWithMinLevel minLevel defaultLogAction) app
runSimpleEnv :: (MonadIO m) => Himari SimpleEnv a -> m a
runSimpleEnv f = do
  env <- mkSimpleEnv
  runHimari env f

-- | `SimpleEnv`のコンテキストのアクションをログを破棄して実行します。
-- テストなど実際のターミナルにログを出力したくない場合に使えます。
runSimpleNoLogEnv :: (MonadIO m) => Himari SimpleEnv a -> m a
runSimpleNoLogEnv = runSimpleEnvWith discardLogAction

-- | `SimpleEnv`のコンテキストのアクションをカスタム出力で実行します。
-- 渡した`LogAction`はレベルで絞り込まずに全てのログを受け取ります。
runSimpleEnvWith
  :: (MonadIO m)
  => LogAction
  -- ^ ログの出力方法。
  -- 例えば`defaultOutput stderr`にすれば標準エラー出力にログが出力されます。
  -- `defaultOutput stdout`にすれば標準出力にログが出力されます。
  -- `defaultLogAction`にすればDebugを含む全てのレベルのログが標準エラー出力に出力されます。
  -- `logActionWithMinLevel LevelInfo defaultLogAction`にすれば、
  -- `runSimpleEnv`と同じくInfo以上のログだけが標準エラー出力に出力されます。
  -> Himari SimpleEnv a
  -- ^ 実行したいアクション。
  -> m a
runSimpleEnvWith logAction' = runHimari (SimpleEnv logAction')

-- | `SimpleEnv`をデフォルト設定で作成します。
-- デフォルト設定ではInfo以上のログだけを標準エラー出力に出力し、
-- Debugのログは捨てます。
-- Debugのログも出力したい場合は`runSimpleEnvWith`を使うか、
-- 作成した`SimpleEnv`の`logAction`を`defaultLogAction`に置き換えてください。
--
-- > env <- set logAction defaultLogAction <$> mkSimpleEnv
mkSimpleEnv :: (MonadIO m) => m SimpleEnv
mkSimpleEnv = return $ SimpleEnv{logAction = logActionWithMinLevel LevelInfo defaultLogAction}
