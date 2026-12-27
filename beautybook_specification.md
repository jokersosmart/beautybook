# BeautyBook 美容美甲預約系統 - 系統規格文件與實作 SOP

**作者：Joker**

## 1. 系統概述

BeautyBook 是一套專為美容、美甲、美睫及手足保養服務設計的預約系統。系統採用 Supabase 作為後端資料庫與驗證服務，提供顧客端與店家端雙向介面，確保預約流程順暢、時段管理精確，並具備嚴格的資料安全控管（RLS）。

### 1.1 核心功能
- **店家端（Dashboard）**：管理店鋪資訊、新增/修改服務項目、管理旗下技師、設定可預約時段、處理預約單（確認/取消/完成）、查看評價。
- **顧客端（App/Web）**：瀏覽店家與服務、選擇技師與時段、建立預約、收到預約提醒、留下評價。

## 2. 資料模型設計 (Data Model)

資料庫設計遵循正規化原則，主要分為店家管理與預約核心兩大區塊。

### 2.1 店家與服務相關
- `salons`：店家基本資訊，包含名稱、地址、聯絡方式及擁有者（`owner_id`）。
- `technicians`：技師資訊，包含專長（`specialties`，以陣列儲存）及簡介。
- `services`：服務項目，包含名稱、類別（如美甲、美睫）、耗時與價格。

### 2.2 預約與排程核心
- `available_slots`：可預約時段。為了防止重複預約，系統針對 `technician_id` 與 `start_time` 建立了唯一索引（`idx_slot_no_overlap`）。
- `bookings`：預約單。記錄顧客、店家、選定時段，並包含狀態（`pending`, `confirmed`, `completed`, `cancelled`）及訂金資訊。

## 3. 資料安全與 RLS 政策 (Security)

系統全面啟用 Supabase 的 Row Level Security (RLS)，確保資料隔離。

| 資料表 | 讀取權限 (SELECT) | 新增/修改/刪除權限 (INSERT/UPDATE/DELETE) |
|--------|-------------------|-------------------------------------------|
| `profiles` | 使用者僅能讀取自己的資料 (`auth.uid() = id`) | 使用者僅能修改自己的資料 |
| `salons` | 所有人可讀取（店家公開資訊） | 僅店家擁有者可操作 |
| `technicians` | 所有人可讀取 | 僅所屬店家的擁有者可操作 |
| `services` | 所有人可讀取 | 僅所屬店家的擁有者可操作 |
| `available_slots` | 所有人可讀取（顧客需查看空檔） | 僅所屬店家的擁有者可操作 |
| `bookings` | 顧客可看自己的預約；店家可看旗下預約 | 顧客僅能新增/修改/取消自己的預約；店家可確認/完成預約 |

### 3.1 自動化觸發器 (Triggers)
- `handle_booking_insert`：當預約狀態變更為 `confirmed` 時，自動將 `available_slots` 標記為已預約。
- `handle_booking_cancel`：當預約被取消時，自動釋放該時段。
- `handle_new_user`：當新使用者註冊時，自動在 `profiles` 建立對應的記錄。

## 4. 實作 SOP (Standard Operating Procedure)

本 SOP 旨在幫助開發者或店家從零到一建置此系統。

### 步驟一：系統初始化與資料庫建立
1. 在 Supabase 建立新專案（`beautybook`）。
2. 執行 DDL 腳本（`001_create_schema.sql`）建立所有資料表與 RLS 政策。
3. 建立初始管理者帳號，並將其 UUID 填入 `salons` 資料表以完成店鋪註冊。

### 步驟二：前端開發與整合
1. **顧客端介面**：使用 React Native 或 Next.js，整合 Supabase Auth 進行登入。首頁需展示店家資訊與服務列表。
2. **時段選擇邏輯**：根據選擇的服務項目與技師，呼叫 Supabase 讀取 `available_slots`（過濾 `is_booked = false`）。
3. **預約提交**：呼叫 Supabase 新增 `bookings`，並透過 Edge Function 或前端邏輯處理訂金支付。

### 步驟三：店家管理系統 (Dashboard)
1. 建立後台管理介面，僅限擁有者登入。
2. 提供服務與技師的 CRUD 介面。
3. 提供時程表（Calendar View），店家可直接拖曳或點擊新增 `available_slots`。

### 步驟四：測試與部署
1. 執行 `002_seed_data.sql` 產生測試資料。
2. 模擬顧客預約流程，確認時段狀態同步更新。
3. 部署至生產環境，確保 `.env` 中的 Supabase URL 與 API Key 正確無誤。

## 5. 版本控制與反悔機制 (Git Workflow)

在開發過程中，應嚴格遵循版本控制，並保留反悔機制。

### 5.1 開發流程
```mermaid
graph LR
    A[工作目錄] -->|git add| B[索引]
    B -->|git commit| C[本地儲存庫]
    C -->|git push| D[遠端儲存庫]
    
    B -->|git reset HEAD| A
    C -->|git reset --soft| B
    C -->|git reset --hard| A
    D -->|git revert| E[新增反向 Commit 到 C]
```

### 5.2 資料庫變更流程
當需要修改資料庫結構時，必須建立新的 Migration 檔案（如 `003_update_services.sql`），並透過 Supabase CLI 或 Dashboard 執行，切勿直接修改舊有 Migration。


## 共用預約核心整合提案（2026-12-28，待審議）

**狀態：提案／隔離原型契約已測，不是已核准產品需求、正式程式碼、資料庫遷移或已部署功能。** 既有規格及勾選狀態保持不變。

### 問題與建議方向
四個既有專案共用「可預約時段、建立請求、確認、取消」的基本問題，不宜再開發第五套重複 App。優先在 BookEase 的既有預約 API 與資料庫層驗證共通契約，再以 adapter 整合顧問平台與兩套 Supabase 規格。各產品既有業務流程、介面及資料保留，不共用敏感資料。共通契約應確保：

- 相同租戶與資源的時段排他；允許多筆 pending 競爭但一個時段僅一筆 confirmed，確認與競爭者狀態處理須在同一資料庫交易。
- 顧客／租戶範圍內的 request idempotency key；同 key 同請求回原結果、同 key 不同時段拒絕。顧客只能讀取／取消自己的預約；授權提供者確認／取消自己的時段；跨租戶不得讀取或修改。
- 取消釋放占用，重複取消、確認結果可安全重送；已取消／衝突請求不能復活；已開始的新請求或首次確認／取消拒絕（保守候選規則，待各產品確認）。
- 取消期限由各產品政策決定；BookEase 原有已確認顧客 24 小時政策保留，不直接套用至其他產品。時區、hold 期限、取消與雙方確認細節須另確認。

### 隔離原型證據
本地、合成資料 Python 3.12.16／SQLite 3.55.0 原型，兩個獨立 DB connection 同時競爭，10/10 契約測試通過；另執行 25 輪完整 suite（250 次測例執行），全部通過；移除時間檢查與 idempotency payload 比較的測試副本，2/2 行為測試如預期失敗。涵蓋雙重確認、重送、跨租戶／顧客隔離、時段重疊、取消釋放、確認取消競爭、開始時間及選填 24 小時邊界。交接檔名 `booking-core-prototype.tar.gz`（SHA-256 `62319289c6a8b8d29730b4ffbe47e6ed7a6843f7abd769916d08faaf3d37a07f`），含來源、原型及測試實錄；未提交程式碼至本 repo。未驗證正式 MySQL/TiDB/PostgreSQL 交易隔離、RLS、Auth、負載、付款、訊息、裝置或 CI；不應視為現有系統通過驗收。

### 來源（固定版本）
- [BookEase：交易程式碼](https://github.com/jokersosmart/booking-system/blob/06f4cadc2c3be08aeb8d28ef2d517507a7566446/src/server/db.ts#L265-L328)
- [ConsultPro 規格](https://github.com/jokersosmart/consultpro/blob/adc848797aa3a8c40fade2ca233d41e57878dec6/consultpro_specification.md)
- [BeautyBook 規格](https://github.com/jokersosmart/beautybook/blob/a10e04d6b75ad37f188d80c3803951d41cf5346f/beautybook_specification.md)
- [顧問預約平台：既有 API](https://github.com/jokersosmart/consultant_booking_platform/blob/aaa5c15b4ff01f52c4bfbe1cc6dfd64a38a68e6a/server/routers.ts#L54-L130)
- [原始技能接案構想 #738](https://github.com/jokersosmart/grok-bot/issues/738)：請求→回應→最終確認，另有跨區、翻譯、競標與押金議題；本次單方提供者確認原型不等同雙方交易成交。上述功能不在本次實作範圍。

### BeautyBook 專屬待辦（尚未執行）
- 保留店家、技師、服務設定與訂金／提醒領域；salon ID 作 tenant、technician ID 作資源，服務長度與權限另行核對。
- [SQL 110–149](https://github.com/jokersosmart/beautybook/blob/a10e04d6b75ad37f188d80c3803951d41cf5346f/beautybook_migrations/001_create_schema.sql#L110-L149) 的 partial unique 只限定相同 start_time 且 is_booked=false；[223–258](https://github.com/jokersosmart/beautybook/blob/a10e04d6b75ad37f188d80c3803951d41cf5346f/beautybook_migrations/001_create_schema.sql#L223-L258) 僅 INSERT confirmed 標記占用，pending→confirmed UPDATE 未見對應 trigger，cancel 會釋放；[430–466](https://github.com/jokersosmart/beautybook/blob/a10e04d6b75ad37f188d80c3803951d41cf5346f/beautybook_migrations/001_create_schema.sql#L430-L466) 隔離 own row 但未明確限制欄位及狀態轉移。以上僅靜態差異，未在正式 DB 執行。
- [ ] 另建 PostgreSQL migration 候選（不改舊 migration），鎖定技師跨服務的重疊區間、確認／取消交易與跨店 FK。
- [ ] 獨立合成 DB 實跑核心契約，加上 RLS、同技師多服務重疊、跨店／技師與服務一致性，保留訂金及通知為獨立待驗證模組。
