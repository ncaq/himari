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
  , capturingLogAction
  ) where

import Data.Text.Encoding (decodeUtf8Lenient)
import Himari.Env
import Himari.SafePrelude
import System.IO (stderr)
import UnliftIO.IORef (IORef, atomicModifyIORef')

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

-- | `capturingLogAction`が集めたログの1件。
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

-- | ログを出力せずに`IORef`へ集めるログ出力。
-- テストなどで出力されたログの中身を検査したい場合に使えます。
--
-- ログは出力された順に`Seq`の末尾へ追加するので、
-- `toList`で取り出せば出力された順に並びます。
-- 追加は`atomicModifyIORef'`で行うので、
-- 複数のスレッドから同時に出力してもログは欠落しません。
capturingLogAction :: IORef (Seq CapturedLog) -> LogAction
capturingLogAction logs _loc _src level msg = do
  -- 追加する前に評価して、
  -- ログの`LogStr`を`IORef`の中に未評価のまま残さないようにします。
  let !captured = CapturedLog level . decodeUtf8Lenient $ fromLogStr msg
  atomicModifyIORef' logs $ \collected -> (collected |> captured, ())
