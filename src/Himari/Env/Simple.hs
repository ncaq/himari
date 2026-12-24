{-# LANGUAGE TemplateHaskell #-}
{-# LANGUAGE Trustworthy #-}

-- | 基本的な環境を提供するモジュール。
-- 単純に実行だけをしたい場合、これで十分結果を手に入れられることが多いです。
module Himari.Env.Simple
  ( SimpleEnv
  , runSimpleEnv
  , runSimpleNoLogEnv
  , runSimpleCapturingEnv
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
-- デフォルト設定では`defaultLogAction`を使うので、
-- Info以上のログだけを標準エラー出力に出力して、Debugのログは捨てます。
-- Debugのログも出力したい場合は`runSimpleEnvWith`を使ってください。
runSimpleEnv :: (MonadIO m) => Himari SimpleEnv a -> m a
runSimpleEnv f = do
  env <- mkSimpleEnv
  runHimari env f

-- | `SimpleEnv`のコンテキストのアクションをログを破棄して実行します。
-- テストなど実際のターミナルにログを出力したくない場合に使えます。
runSimpleNoLogEnv :: (MonadIO m) => Himari SimpleEnv a -> m a
runSimpleNoLogEnv = runSimpleEnvWith discardLogAction

-- | `SimpleEnv`のコンテキストのアクションをログを集めながら実行します。
-- テストなどで出力されたログの中身を検査したい場合に使えます。
-- 集めたログは出力された順に並べて結果と共に返します。
--
-- アクションが`ExitCode`の例外で終わった場合も、
-- 結果を`Left`にして、それまでに集めたログと共に返します。
-- `exitFailure`などで終わるアクションのログを検査するためです。
-- `ExitCode`以外の例外はそのまま伝播するので、ログは返りません。
runSimpleCapturingEnv :: (MonadIO m) => Himari SimpleEnv a -> m (Either ExitCode a, [CapturedLog])
runSimpleCapturingEnv action =
  withCapturingLogAction $ \logAction' -> runSimpleEnvWith logAction' (try action)

-- | `SimpleEnv`のコンテキストのアクションをカスタム出力で実行します。
runSimpleEnvWith
  :: (MonadIO m)
  => LogAction
  -- ^ ログの出力方法。
  -- レベルで絞り込まずに全てのログを渡します。
  -- 例えば`defaultOutput stderr`にすれば、
  -- Debugを含む全てのレベルのログが標準エラー出力に出力されます。
  -- `defaultOutput stdout`にすれば標準出力にログが出力されます。
  -- レベルで絞り込みたい場合は`logActionWithMinLevel`と組み合わせてください。
  -> Himari SimpleEnv a
  -- ^ 実行したいアクション。
  -> m a
runSimpleEnvWith logAction' = runHimari (SimpleEnv logAction')

-- | `SimpleEnv`をデフォルト設定で作成します。
-- デフォルト設定の内容は`runSimpleEnv`と同じです。
mkSimpleEnv :: (MonadIO m) => m SimpleEnv
mkSimpleEnv = return $ SimpleEnv{logAction = defaultLogAction}
