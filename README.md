# rfc.nvim

[![License: MITNC-1.0](https://img.shields.io/badge/License-MITNC--1.0-red.svg)](https://github.com/the-shop/mitnc/blob/main/LICENSE)

---

在 Neovim 裡閱讀 RFC 純文字、跳轉章節、追蹤引用與複製章節網址

直接輸入 `:RFC 7519 4.1.4` 就能讀到 JWT 的 exp 欄位定義

預設使用記憶體快取與精簡閱讀模式，無須安裝第三方 Neovim 插件

## 安裝

需要 Neovim 0.11 以上版本與支援 HTTPS 的 curl

在 macOS 或 Linux 使用 Neovim 原生套件目錄安裝，先切換到 ZIP 所在的目錄再執行下列指令

    mkdir -p "${XDG_DATA_HOME:-$HOME/.local/share}"/nvim/site/pack/local/start
    unzip rfc.nvim.zip -d "${XDG_DATA_HOME:-$HOME/.local/share}"/nvim/site/pack/local/start

若使用 NVIM_APPNAME 或自訂資料目錄，可在 Neovim 執行 `:echo stdpath('data')` 確認實際路徑

將解壓後的 rfc.nvim 目錄放在該路徑下的 site/pack/local/start 即可

重新啟動 Neovim 後可直接使用，不必呼叫 setup

    :checkhealth rfc
    :help rfc
    :RFC 7519 4.1.4

若從原始碼安裝且沒有說明標籤，可在載入插件後執行下列指令

    :helptags ALL

## 第一次閱讀

1. 輸入 `:RFC 7519 4.1.4` 直達 exp 欄位的正文
2. 按 `]m` 找到下一個 MUST、SHOULD 或 MAY
3. 按 `gy` 複製目前章節的 HTML 網址
4. 按 `gO` 開啟章節目錄並用 Enter 選取章節
5. 按 `]r` 移到下一處 RFC 引用，再按 `Ctrl-]` 開啟引用文件
6. 按 `Ctrl-t` 返回先前的閱讀位置，按 `q` 離開閱讀器

## 指令

    :RFC
    :RFC 7519
    :RFC 7519 4.1
    :RFC 7519 4.1.4
    :RFC 7519 A.2
    :RFC! 7519
    :RFC! 8725 2.1
    :RFCCacheClear 7519
    :RFCCacheClear

- 不帶參數時會提示輸入 RFC 編號與選填的章節
- 編號可以寫成 7519 或 RFC7519
- 附錄可使用 A 或 A.2 這類編號
- 在 RFC 指令後加上驚嘆號可略過快取重新下載
- RFCCacheClear 可清除指定編號或目前快取模式的全部項目
- 清除快取不會關閉已開啟的文件，立即更新目前文件請按 gr

## 閱讀快捷鍵

快捷鍵只在 RFC 閱讀 buffer 的一般模式生效

- `q` 離開閱讀器並返回原本的 buffer
- `?` 顯示實際啟用的快捷鍵，按 q 或 Esc 關閉說明
- `<CR>` 跳至目錄對應的正文、章節引用或其他 RFC
- `<C-]>` 開啟游標所在或同一行最接近的 RFC 引用
- `<C-t>` 返回這個視窗的上一個閱讀位置
- `]]` 與 `[[` 前往下一節或上一節
- `]r` 與 `[r` 前往下一個或上一個 RFC 引用
- `]m` 與 `[m` 前往下一個或上一個大寫的 MUST、SHOULD 或 MAY
- `gO` 在目前視窗的 Location List 開啟章節目錄
- `gx` 使用系統預設瀏覽器開啟這份 RFC 的 HTML 版本
- `gc` 切換 clean 與 original 並盡量保留原文位置
- `gr` 重新下載目前文件，更新失敗時保留原有內容
- `gy` 複製目前章節的網址，第一節之前會複製整份文件的網址

移動指令可搭配次數，例如輸入 `3]m` 前往第三個符合的關鍵字

目錄只使用視窗的位置清單，不會改寫全域 Quickfix 清單

使用 `:lclose` 關閉目錄，使用 `:lolder` 查看先前的位置清單

若未設定系統剪貼簿，gy 會寫入未命名暫存器，回到可編輯的 buffer 後按 p 即可貼上

## 自訂設定

以下是預設值，可將需要調整的欄位放入 init.lua

    require("rfc").setup({                              -- 所有欄位都可省略
      language = "auto",                                -- auto 或 en 或 zh_TW
      mode = "clean",                                   -- clean 或 original
      cache = "memory",                                 -- memory 或 disk 或 none
      cache_dir = vim.fn.stdpath("cache") .. "/rfc",    -- 只在 disk 模式使用
      timeout = 20,                                     -- curl 逾時秒數
      curl = "curl",                                    -- 執行檔名稱或絕對路徑
      keymaps = {},                                     -- 保留預設快捷鍵
    })                                                  -- 完成設定

以下範例會固定使用繁體中文、保留記憶體快取、變更目錄快捷鍵並停用瀏覽器快捷鍵

    require("rfc").setup({           -- 自訂閱讀偏好
      language = "zh_TW",            -- 使用繁體中文介面
      cache = "memory",              -- 結束 Neovim 後釋放
      keymaps = {                    -- 僅調整列出的功能
        toc = "<leader>ro",          -- 開啟目錄
        browser = false,             -- 停用 gx
      },                             -- 其餘快捷鍵維持預設
    })                               -- 完成設定

設定 `keymaps = false` 可停用所有內建快捷鍵，完整動作名稱請參閱說明文件的 rfc-keymaps

自動語言會依序檢查 LC_ALL、LC_MESSAGES、LANG 與 LANGUAGE 的第一個非空值

繁體中文環境使用 zh_TW，其餘環境使用 en，RFC 正文始終保留原文

## 快取與連線

- memory 在目前的 Neovim 行程中保存已下載的原文，結束後釋放
- disk 在快取目錄保存純文字，例如 rfc7519.txt，可跨行程離線重讀
- none 不另存已關閉的文件，離開後再開啟會重新下載

三種模式都會重用仍在顯示的同一份 RFC buffer，切換閱讀模式不需要重新下載

快取不會自動過期，可用 `:RFC!` 重新下載或用 RFCCacheClear 清除

首次下載會透過 vim.system 非同步執行 curl，來源為 https://www.rfc-editor.org/rfc/rfc7519.txt

實際網址會依 RFC 編號變化，每次下載上限為 16 MiB

閱讀器使用唯讀的 nofile buffer，停用 swap、持久化 undo 與 modeline

預設不建立 RFC 文件快取檔，Neovim 自身的指令歷史與系統紀錄仍由各自的設定控制

## 顯示與導覽限制

clean 會移除辨識到的頁首、頁尾與換頁字元，並將連續空白行縮成一行

original 保留原文排版與分頁，適合檢視 ASCII 圖表與比對原文行號

兩種模式都會正規化換行並去除開頭的 UTF-8 BOM

章節辨識依據純文字標題，早期 RFC 的羅馬數字、不規則縮排及跨行引用可能無法完整辨識

遇到這類文件可按 gc 查看原始版面，再用 Neovim 內建的搜尋功能定位

視窗各自記錄最近 100 個閱讀位置，同一份 RFC 在多個視窗共用顯示模式

## 疑難排解

- 無法下載時先執行 `:checkhealth rfc` 檢查 curl 路徑與快取設定
- 若伺服器回傳錯誤，畫面會顯示 curl 訊息，按 gr 可重試
- 沒有語法顏色時可執行 `:syntax enable` 並確認 filetype 為 rfc
- 如需變更快捷鍵請執行 `:help rfc-keymaps` 查看動作名稱
- 如需了解 Lua 介面請執行 `:help rfc-api` 查看範例

## 執行測試

在專案根目錄執行離線測試，測試資料由程式建立，不會連線到 RFC Editor

    nvim -u NONE -i NONE -l tests/run.lua
