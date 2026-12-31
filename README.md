# rfc.nvim

[![License: MITNC-1.1](https://img.shields.io/badge/License-MITNC--1.1-red.svg)](https://github.com/the-shop/mitnc/blob/v1.1/LICENSE)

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

## 不知道 RFC 編號時先搜尋

    :RFCSearch JWT
    :RFCSearch JSON Web Token
    :RFCSearch
    :RFCSearch! JWT

輸入 `:RFCSearch` 會提示輸入關鍵字，也可以直接把關鍵字接在指令後面

第一次搜尋會透過 curl 非同步下載 RFC Editor 的 XML 索引，之後在本機比對，搜尋字串不會傳給網站

預設將解析結果保存在記憶體中，只有選定文件後才下載對應的 RFC 正文

搜尋範圍包含編號、標題、官方關鍵字與摘要，不會逐份搜尋全文

英文不分大小寫，以空白分隔的詞都必須出現，完整的標題或縮寫符合時會優先顯示

例如搜尋 JWT 時可找到下列文件

- RFC 7519　JSON Web Token
- RFC 8725　JSON Web Token Best Current Practices
- RFC 7797　JSON Web Signature Unencoded Payload Option

結果以浮動視窗列出 RFC 編號與完整標題，按 j 或 k 移動，按 Enter 開啟，按 q 或 Esc 取消

可用 Neovim 內建的 / 再搜尋結果清單，按 n 或 N 繼續尋找

使用 `:RFCSearch! JWT` 可更新索引再搜尋，若更新失敗會嘗試沿用舊索引

使用 `:RFCCacheClear index` 只清除索引，使用 `:RFCCacheClear` 同時清除索引與文件快取

## 使用 Neovim 原生 Jump List

1. 從編輯中的檔案輸入 `:RFCSearch JWT` 並選擇 RFC 8725
2. 按 `]r` 移到指向 RFC 7519 的引用上，再按 `<C-]>` 或 Enter 開啟文件
3. 輸入 `:RFC 7519 4.1.4` 直達 exp 欄位的定義
4. 按 `<C-o>` 回到 RFC 7519 原本的位置，再按一次回到 RFC 8725 的引用位置
5. 繼續按 `<C-o>` 可回到原本的編輯畫面，按 `<C-i>` 則依序往前跳

使用 `:jumps` 查看目前視窗的跳轉清單，數字前綴也能使用，例如 `2<C-o>` 可往回跳兩步

上述範例假設中途沒有其他跳轉，實際順序會受到搜尋、標記與其他 Neovim 跳轉操作影響

- 切換 RFC、選取搜尋結果、在同一份文件指定另一節及跟隨引用時會使用原生跳轉
- `]]` 與 `[[` 切換章節會留下跳轉位置
- `gO` 開啟目錄後選取另一節才會跳轉，單純開啟目錄不會新增閱讀位置
- `]r`、`[r`、`]m`、`[m` 只移動游標，方便連續掃讀引用與規範關鍵字
- `gc` 切換排版不新增跳轉，按 `q` 可直接離開閱讀器

插件不會映射 `<C-o>` 和 `<C-i>`，也不會更改 jumpoptions 或清除你的跳轉清單

### 從舊版升級

新版已移除 `:RFCBack` 和自訂返回紀錄，不再綁定 `<C-t>` 或 Backspace

舊的 keymaps.back 與 keymaps.back_alt 設定會被忽略，可從 init.lua 移除

若 `<C-i>` 沒有效果，請檢查終端機是否把它當成 Tab，以及下面的按鍵是否已被其他設定映射

- 使用 `:verbose nmap <C-o>` 檢查往回跳轉的映射
- 使用 `:verbose nmap <C-i>` 檢查往前跳轉的映射
- 使用 `:verbose nmap <Tab>` 檢查 Tab 的映射

請注意 `<C-]>` 使用右方括號，左方括號的 `<C-[>` 通常等同 Esc

若確定要用左方括號跳轉，可在 setup 加入以下設定，這也會改變閱讀器一般模式的 Esc 行為

    require("rfc").setup({ keymaps = { citation = "<C-[>" } })  -- 選用設定

## 第一次閱讀

1. 輸入 `:RFC 7519 4.1.4` 直達 exp 欄位的正文
2. 按 `]m` 找到下一個 MUST、SHOULD 或 MAY
3. 按 `gy` 複製目前章節的 HTML 網址
4. 按 `gO` 開啟章節目錄並用 Enter 選取章節
5. 按 `]r` 移到下一處 RFC 引用，再按 `Ctrl-]` 開啟引用文件
6. 按 `Ctrl-o` 回到引用位置，按 `q` 離開閱讀器

## 指令

    :RFC
    :RFC 7519
    :RFC 7519 4.1
    :RFC 7519 4.1.4
    :RFC 7519 A.2
    :RFC! 7519
    :RFC! 8725 2.1
    :jumps
    :RFCCleanup
    :RFCCacheClear 7519
    :RFCCacheClear

- 不帶參數時會提示輸入 RFC 編號與選填的章節
- 編號可以寫成 7519 或 RFC7519
- 附錄可使用 A 或 A.2 這類編號
- 在 RFC 指令後加上驚嘆號可略過快取重新下載
- RFCCacheClear 可清除指定編號或目前快取模式的全部項目
- 清除快取不會關閉已開啟的文件，立即更新目前文件請按 gr

## 閱讀快捷鍵

除了原生跳轉鍵，以下預設快捷鍵只在 RFC 閱讀 buffer 的一般模式生效

- `q` 離開閱讀器並返回原本的 buffer
- `?` 顯示實際啟用的快捷鍵，按 q 或 Esc 關閉說明
- `<CR>` 跳至目錄對應的正文、章節引用或其他 RFC
- `<C-]>` 開啟游標所在或同一行最接近的 RFC 引用
- `<C-o>` 往回跳，`<C-i>` 往前跳，使用 Neovim 原生行為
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
- none 不另存下載快取，文件的 buffer 被回收後再開啟就要重新下載

三種模式都會重用仍在顯示或保留於跳轉清單中的 RFC buffer，切換閱讀模式不需要重新下載

快取不會自動過期，可用 `:RFC!` 重新下載或用 RFCCacheClear 清除

首次下載會透過 vim.system 非同步執行 curl，來源為 https://www.rfc-editor.org/rfc/rfc7519.txt

實際網址會依 RFC 編號變化，每份 RFC 正文下載上限為 16 MiB

搜尋索引來源為 https://www.rfc-editor.org/rfc-index.xml

索引下載上限為 32 MiB，disk 模式會存成 rfc-index.xml，none 模式會在每次搜尋時重新下載

若要離線閱讀，請先使用 disk 模式搜尋並開啟所需的 RFC 以保存索引與正文

閱讀器使用唯讀的 nofile buffer，停用 swap、持久化 undo 與 modeline

預設不建立 RFC 文件快取檔，Neovim 自身的指令歷史與系統紀錄仍由各自的設定控制

## 隱藏 buffer 與記憶體回收

同一視窗切換 RFC 時，舊文件會先隱藏，這能保留原生 Jump List 使用的 buffer 編號

當文件離開所有視窗，插件會釋放章節、引用、關鍵字與行號索引，重新進入時再從原文建立索引

隱藏文件只要仍被任何視窗的 Jump List 引用，就會保留原文與 Neovim buffer，這也包含其他分頁和可往前跳的位置

文件隱藏、視窗或分頁關閉及一般模式游標閒置時，插件會檢查並回收已無跳轉紀錄的隱藏文件

- `:RFCCleanup` 立即執行同樣的檢查，保留仍可往返的文件
- `:RFCCleanup!` 強制回收隱藏且未修改的 RFC buffer，可能失去對應的跳轉位置
- `:RFCCacheClear` 清除目前快取模式下的資料，不影響仍可跳轉的 buffer

兩種回收指令都會保留正在顯示的文件，也不會移除其他插件或編輯中的 buffer

預設 memory 快取仍會另外保留下載的原文與搜尋索引，若想一併釋放這些資料可再執行 RFCCacheClear

## 顯示與導覽限制

clean 會移除辨識到的頁首、頁尾與換頁字元，並將連續空白行縮成一行

original 保留原文排版與分頁，適合檢視 ASCII 圖表與比對原文行號

兩種模式都會正規化換行並去除開頭的 UTF-8 BOM

章節辨識依據純文字標題，早期 RFC 的羅馬數字、不規則縮排及跨行引用可能無法完整辨識

遇到這類文件可按 gc 查看原始版面，再用 Neovim 內建的搜尋功能定位

同一份 RFC 的所有視窗共用顯示模式，每個視窗保留各自的游標與閱讀位置

切換時只插入或刪除排版有差異的行，原本正文的跳轉位置會依新行號調整

如果位置落在精簡模式省略的頁首、頁尾或空白行，會移到附近仍保留的行，切回後無法精確還原被省略的那一行

## 疑難排解

- 無法下載時先執行 `:checkhealth rfc` 檢查 curl 路徑與快取設定
- 若伺服器回傳錯誤，畫面會顯示 curl 訊息，按 gr 可重試
- 沒有語法顏色時可執行 `:syntax enable` 並確認 filetype 為 rfc
- 如需變更快捷鍵請執行 `:help rfc-keymaps` 查看動作名稱
- 如需了解 Lua 介面請執行 `:help rfc-api` 查看範例

## 執行測試

在專案根目錄執行離線測試，測試資料由程式建立，不會連線到 RFC Editor

    nvim -u NONE -i NONE -l tests/run.lua
