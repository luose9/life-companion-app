# 生成 Mermaid 图为 PNG（使用 npx 安装 mermaid-cli）
# 用法: .\make_diagrams.ps1

$files = Get-ChildItem -Path . -Filter *.mmd
foreach ($f in $files) {
    $in = $f.FullName
    $out = Join-Path $f.DirectoryName ($f.BaseName + '.png')
    Write-Host "Rendering $in -> $out"
    npx -y @mermaid-js/mermaid-cli -i "$in" -o "$out" -t default
}
