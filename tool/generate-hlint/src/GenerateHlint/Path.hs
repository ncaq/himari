-- | プロジェクトの中のファイルの場所。
module GenerateHlint.Path
  ( dhallSourcePath
  , cabalFilePath
  , hlintYamlPath
  , fourmoluYamlPath
  , readmePath
  , findProjectRoot
  ) where

import Data.List qualified as L
import GenerateHlint.Exception
import Himari

-- | プロジェクトルートから見たDhallソースのエントリーポイント。
dhallSourcePath :: FilePath
dhallSourcePath = "hlint" </> "hlint.dhall"

-- | プロジェクトルートから見たhimariのcabalファイル。
-- 生成するファイルに書くバージョンをここから読みます。
cabalFilePath :: FilePath
cabalFilePath = "himari.cabal"

-- | プロジェクトルートから見た生成先。
hlintYamlPath :: FilePath
hlintYamlPath = ".hlint.yaml"

-- | プロジェクトルートから見たfourmoluの設定ファイル。
-- 手書きのファイルですが、先頭のバージョンの行だけを書き換えます。
fourmoluYamlPath :: FilePath
fourmoluYamlPath = "fourmolu.yaml"

-- | プロジェクトルートから見たREADME。
-- 手書きのファイルですが、リリースのタグを指す参照と言語拡張の一覧だけを書き換えます。
readmePath :: FilePath
readmePath = "README.md"

-- | 指定したディレクトリから上に向かって、Dhallソースを持つプロジェクトルートを探します。
-- 近いディレクトリから順に調べて、最初に見つかったものを返します。
findProjectRoot :: (MonadIO m, MonadThrow m) => FilePath -> m FilePath
findProjectRoot start = foldr orParent (throwM $ ProjectRootNotFound start) (ancestors start)
 where
  orParent dir searchParent = do
    found <- doesFileExist (dir </> dhallSourcePath)
    if found then pure dir else searchParent

-- | 指定したディレクトリ自身と、ファイルシステムのルートまでの全ての親ディレクトリ。
-- 近いものから順に並びます。
ancestors :: FilePath -> [FilePath]
ancestors start = start : L.unfoldr parentOf start
 where
  parentOf dir =
    let parent = takeDirectory dir
     in if parent == dir then Nothing else Just (parent, parent)
