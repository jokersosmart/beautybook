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
