# 變更紀錄

依循 [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) 整理變更，正式版號採用 [Semantic Versioning](https://semver.org/spec/v2.0.0.html)

## [Unreleased]

### Added

- 新增 `:RFCSearch [關鍵字]`，可依 RFC 編號、標題、關鍵字與摘要在本機搜尋，使用內建浮動視窗選取文件
- 新增 `:RFCSearch!` 更新官方索引與 `:RFCCacheClear index` 清除索引，沿用 memory、disk 與 none 模式
- 新增 `:RFCBack` 與 Backspace 返回操作

- 新增獨立的 RFC 純文字閱讀器，透過 Neovim 內建 Lua API 與系統 curl 非同步下載
- 提供 `:RFC [編號] [章節]`、`:RFC!` 與 `:RFCCacheClear [編號]`
- 提供 memory、disk 與 none 快取模式，預設使用 memory
- 支援章節與附錄跳轉、RFC 交叉引用、視窗獨立返回紀錄與 Location List 目錄
- 支援 clean 與 original 模式切換、RFC 語法高亮及規範關鍵字導覽
- 支援複製章節網址、開啟 HTML 版本、自訂快捷鍵與浮動快捷鍵說明
- 提供英文與繁體中文介面、健康檢查、Neovim 說明文件及離線整合測試

### Fixed

- 單一視窗的返回紀錄用完後，繼續按 Ctrl-t 可回到進入閱讀器前的 buffer
- 跨 RFC 返回時會還原游標與捲動位置，從搜尋結果開啟文件也沿用原本視窗的歷史紀錄
