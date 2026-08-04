-- ============================================================
-- BeautyBook 美容美甲預約系統
-- Migration 002: 範例資料 (Seed Data)
-- 需要先建立一個管理者帳號後再執行此檔案
-- ============================================================

-- 注意：以下 SQL 需要在 Supabase Dashboard 中先建立一個使用者帳號
-- 然後將該帳號的 UUID 填入 :admin_id 變數中執行
-- 或者直接替換為您建立的使用者 ID

-- 範例店家（請替換 owner_id）
-- INSERT INTO public.salons (owner_id, name, description, address, phone, email)
-- VALUES (
--   'YOUR_AUTH_USER_UUID_HERE',
--   '指尖藝術 Nail Art Studio',
--   '提供專業美甲、美睫、手足保養服務。我們致力於為每一位顧客創造獨特的指尖美學體驗。',
--   '台北市大安區忠孝東路四段 100 號 3 樓',
--   '02-2700-1234',
--   'hello@beautybook.example'
-- );

-- 範例服務項目
-- INSERT INTO public.services (salon_id, name, category, description, duration_minutes, price)
-- VALUES
--   ('YOUR_SALON_UUID', '法式美甲設計', '美甲', '經典法式美甲，含指形修整與保養', 60, 800),
--   ('YOUR_SALON_UUID', '光療指甲延長', '美甲', '健康指甲延長技術，堅固耐用', 90, 1200),
--   ('YOUR_SALON_UUID', '日系手繪美甲', '美甲', '精緻日系風格手繪設計', 90, 1500),
--   ('YOUR_SALON_UUID', '專業美睫 (自然款)', '美睫', '自然濃密款，適合日常上班', 60, 1200),
--   ('YOUR_SALON_UUID', '專業美睫 (濃密款)', '美睫', '濃密捲翹款，適合約會聚會', 75, 1500),
--   ('YOUR_SALON_UUID', '手足保養套組', '手足保養', '深層去角質 + 手部/腳部滋養', 45, 600);

-- 範例技師
-- INSERT INTO public.technicians (salon_id, name, specialties, bio)
-- VALUES
--   ('YOUR_SALON_UUID', '林小美', ARRAY['美甲', '光療'], '十年美甲經驗，擅長日系手繪風格'),
--   ('YOUR_SALON_UUID', '陳雅婷', ARRAY['美睫', '紋繡'], '國際美睫師認證，專攻自然款美睫'),
--   ('YOUR_SALON_UUID', '王怡君', ARRAY['手足保養', '美甲'], '專業手足保養技師，溫和細膩');
