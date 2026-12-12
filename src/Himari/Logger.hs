{-# LANGUAGE Safe #-}
{-# LANGUAGE NoGeneralizedNewtypeDeriving #-}

-- | Logger utilities for Himari.
module Himari.Logger
  ( HasLogAction (..)
  , LogAction
  , defaultMonadLoggerLog
  , defaultLogAction
  , discardLogAction
  , CapturedLog (..)
  , withCapturingLogAction
  ) where

import Data.Text.Encoding (decodeUtf8Lenient)
import Himari.Env
import Himari.SafePrelude
import System.IO (stderr)

-- `UnliftIO.STM`は`flushTQueue`をエクスポートしていないので、stmから直接importします。
-- エクスポートを追加するPRがマージされたら`UnliftIO.STM`からのimportに戻せます。
-- https://github.com/fpco/unliftio/pull/116
import Control.Concurrent.STM.TQueue (flushTQueue)
import UnliftIO.STM (atomically, newTQueueIO, writeTQueue)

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

-- | `withCapturingLogAction`が集めたログの1件。
-- テストでメッセージの内容を比べやすいように、
-- ログの位置情報と出所は持たずにレベルとメッセージだけを持ちます。
data CapturedLog = CapturedLog
  { capturedLogLevel :: LogLevel
  -- ^ ログのレベル。
  , capturedLogMessage :: Text
  -- ^ ログのメッセージ。
  -- UTF-8として不正なバイト列は置換文字に置き換えます。
  }
  deriving (Eq, Generic, Show)

-- | ログを出力せずに集めるログ出力を渡してアクションを実行します。
-- アクションの結果と、集めたログを出力された順に並べたものを返します。
-- テストなどで出力されたログの中身を検査したい場合に使えます。
--
-- ログを溜める入れ物はこの関数の中に隠しているので、
-- 呼び出し側が可変な参照を扱う必要はありません。
-- 複数のスレッドから同時に出力してもログは欠落しません。
--
-- アクションが例外で終わった場合は例外がそのまま伝播するので、ログは返りません。
-- 例外で終わるアクションのログを検査したい場合は、アクションの中で例外を受けてください。
withCapturingLogAction :: (MonadIO m) => (LogAction -> m a) -> m (a, [CapturedLog])
withCapturingLogAction action = do
  logs <- newTQueueIO
  result <- action $ \_loc _src level msg -> do
    -- 追加する前に評価して、
    -- ログの`LogStr`をキューの中に未評価のまま残さないようにします。
    let !captured = CapturedLog level . decodeUtf8Lenient $ fromLogStr msg
    atomically $ writeTQueue logs captured
  (result,) <$> atomically (flushTQueue logs)
