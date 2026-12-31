# 變更紀錄

依循 [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) 整理變更，正式版號採用 [Semantic Versioning](https://semver.org/spec/v2.0.0.html)

## [Unreleased]

### Added

- 新增 `:RFCSearch [關鍵字]`，可依 RFC 編號、標題、關鍵字與摘要在本機搜尋，使用內建浮動視窗選取文件
- 新增 `:RFCSearch!` 更新官方索引與 `:RFCCacheClear index` 清除索引，沿用 memory、disk 與 none 模式
- 新增 `:RFCCleanup` 與 `:RFCCleanup!`，分別用於安全回收與強制回收隱藏的 RFC buffer
- 新增獨立的 RFC 純文字閱讀器，透過 Neovim 內建 Lua API 與系統 curl 非同步下載
- 提供 `:RFC [編號] [章節]`、`:RFC!` 與 `:RFCCacheClear [編號]`
- 提供 memory、disk 與 none 快取模式，預設使用 memory
- 支援章節與附錄跳轉、RFC 交叉引用、原生 Jump List與 Location List 目錄
- 支援 clean 與 original 模式切換、RFC 語法高亮及規範關鍵字導覽
- 支援複製章節網址、開啟 HTML 版本、自訂快捷鍵與浮動快捷鍵說明
- 提供英文與繁體中文介面、健康檢查、Neovim 說明文件及離線整合測試

### Changed

- 章節跳轉、跨 RFC 引用、搜尋結果與位置清單整合 Neovim 原生 Jump List，使用 Ctrl-O、Ctrl-I 與 :jumps
- 逐筆移動到引用或 MUST、SHOULD、MAY 時不加入跳轉清單
- 隱藏文件會釋放解析索引，所有視窗的跳轉清單都不再引用後才自動回收 buffer
- none 模式不建立下載快取，原生跳轉仍可使用保留中的 buffer

### Removed

- 移除自訂 history、:RFCBack、Ctrl-T 與 Backspace 預設返回映射
- 舊版 keymaps.back 與 keymaps.back_alt 設定不再生效

### Fixed

- 在單一視窗閱讀多份 RFC 後可從原始編輯畫面往前跳回引用與章節
- 切換 clean 與 original 時依原文行號局部更新排版，保留正文的跳轉位置與各視窗游標
- 手動卸載 RFC buffer 時釋放相關事件處理函式與下載工作
