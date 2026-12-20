# 実行ファイルに引数や`PATH`を足すラッパーを作ります。
# シェルスクリプトを書かずにmakeWrapperで包みます。
# `name`はラッパーの名前で、`exe`は包む`package`の実行ファイルの名前です。
# `args`は利用者が渡す引数の前に置く引数で、
# `path`は`PATH`の前に足すパッケージです。
pkgs:
{
  name,
  package,
  exe ? name,
  args ? [ ],
  path ? [ ],
}:
pkgs.runCommand name
  {
    nativeBuildInputs = [ pkgs.makeWrapper ];
    meta.mainProgram = name;
  }
  ''
    makeWrapper ${pkgs.lib.getExe' package exe} "$out/bin/${name}" \
      ${pkgs.lib.concatMapStringsSep " " (arg: "--add-flag ${pkgs.lib.escapeShellArg arg}") args} \
      ${pkgs.lib.optionalString (path != [ ]) "--prefix PATH : ${pkgs.lib.makeBinPath path}"}
  ''
