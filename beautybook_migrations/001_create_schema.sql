-- ============================================================
-- BeautyBook 美容美甲預約系統
-- Migration 001: 完整資料表結構與 RLS 政策
-- 專案 ID: rkdmuqgfdudgtyvcjebu
-- ============================================================

-- 啟用必要擴充
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- ============================================================
-- 1. ENUM TYPES
-- ============================================================

CREATE TYPE booking_status AS ENUM (
  'pending',      -- 待確認
  'confirmed',    -- 已確認
  'completed',    -- 已完成
  'cancelled'     -- 已取消
);

CREATE TYPE user_role AS ENUM (
  'customer',     -- 一般顧客
  'technician',   -- 技師
  'admin'         -- 店家管理者
);

-- ============================================================
-- 2. PROFILES TABLE (擴充 auth.users)
-- ============================================================

CREATE TABLE public.profiles (
  id              UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  role            user_role NOT NULL DEFAULT 'customer',
  full_name       TEXT,
  phone           TEXT,
  avatar_url      TEXT,
  salon_id        UUID,  -- 若為技師或管理者，關聯其所屬店家
  created_at      TIMESTAMPTZ DEFAULT NOW(),
  updated_at      TIMESTAMPTZ DEFAULT NOW()
);

COMMENT ON TABLE public.profiles IS '使用者資料檔，擴充 Supabase Auth';
COMMENT ON COLUMN public.profiles.salon_id IS '若為技師或管理者，此欄位記錄其所屬店家 ID';

-- ============================================================
-- 3. SALONS TABLE (店家資訊)
-- ============================================================

CREATE TABLE public.salons (
  id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  owner_id        UUID NOT NULL REFERENCES auth.users(id),
  name            TEXT NOT NULL,
  description     TEXT,
  address         TEXT NOT NULL,
  phone           TEXT,
  email           TEXT,
  avatar_url      TEXT,
  is_active       BOOLEAN DEFAULT TRUE,
  created_at      TIMESTAMPTZ DEFAULT NOW(),
  updated_at      TIMESTAMPTZ DEFAULT NOW()
);

COMMENT ON TABLE public.salons IS '店家基本資訊';
COMMENT ON COLUMN public.salons.owner_id IS '店家擁有者的 auth.uid()';

-- ============================================================
-- 4. TECHNICIANS TABLE (技師資訊)
-- ============================================================

CREATE TABLE public.technicians (
  id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  salon_id        UUID NOT NULL REFERENCES public.salons(id) ON DELETE CASCADE,
  name            TEXT NOT NULL,
  avatar_url      TEXT,
  specialties     TEXT[],  -- 專長標籤，如 {美甲, 美睫, 手足保養}
  bio             TEXT,
  is_active       BOOLEAN DEFAULT TRUE,
  created_at      TIMESTAMPTZ DEFAULT NOW(),
  updated_at      TIMESTAMPTZ DEFAULT NOW()
);

COMMENT ON TABLE public.technicians IS '店家旗下的技師資訊';
COMMENT ON COLUMN public.technicians.specialties IS '專長標籤陣列';

-- ============================================================
-- 5. SERVICES TABLE (服務項目)
-- ============================================================

CREATE TABLE public.services (
  id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  salon_id        UUID NOT NULL REFERENCES public.salons(id) ON DELETE CASCADE,
  name            TEXT NOT NULL,
  category        TEXT NOT NULL,  -- 如：美甲、美睫、手足保養、紋繡
  description     TEXT,
  duration_minutes INTEGER NOT NULL CHECK (duration_minutes > 0),
  price           NUMERIC(10, 2) NOT NULL CHECK (price >= 0),
  image_url       TEXT,
  is_active       BOOLEAN DEFAULT TRUE,
  created_at      TIMESTAMPTZ DEFAULT NOW(),
  updated_at      TIMESTAMPTZ DEFAULT NOW()
);

COMMENT ON TABLE public.services IS '店家提供的服務項目';

-- ============================================================
-- 6. AVAILABLE_SLOTS TABLE (可預約時段)
-- ============================================================

CREATE TABLE public.available_slots (
  id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  salon_id        UUID NOT NULL REFERENCES public.salons(id) ON DELETE CASCADE,
  technician_id   UUID NOT NULL REFERENCES public.technicians(id) ON DELETE CASCADE,
  service_id      UUID NOT NULL REFERENCES public.services(id) ON DELETE CASCADE,
  start_time      TIMESTAMPTZ NOT NULL,
  end_time        TIMESTAMPTZ NOT NULL,
  is_booked       BOOLEAN DEFAULT FALSE,
  created_at      TIMESTAMPTZ DEFAULT NOW()
);

-- 確保同一技師同一時段不會重複
CREATE UNIQUE INDEX idx_slot_no_overlap
  ON public.available_slots (technician_id, start_time)
  WHERE is_booked = FALSE;

COMMENT ON TABLE public.available_slots IS '技師的可預約時段';
COMMENT ON COLUMN public.available_slots.service_id IS '該時段專用於特定服務項目';

-- ============================================================
-- 7. BOOKINGS TABLE (預約單)
-- ============================================================

CREATE TABLE public.bookings (
  id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  customer_id     UUID NOT NULL REFERENCES auth.users(id),
  salon_id        UUID NOT NULL REFERENCES public.salons(id) ON DELETE CASCADE,
  slot_id         UUID NOT NULL REFERENCES public.available_slots(id),
  status          booking_status NOT NULL DEFAULT 'pending',
  notes           TEXT,
  deposit_amount  NUMERIC(10, 2),  -- 訂金金額
  is_paid         BOOLEAN DEFAULT FALSE,
  created_at      TIMESTAMPTZ DEFAULT NOW(),
  updated_at      TIMESTAMPTZ DEFAULT NOW(),
  cancelled_at    TIMESTAMPTZ,
  cancelled_reason TEXT
);

COMMENT ON TABLE public.bookings IS '顧客的預約記錄';
COMMENT ON COLUMN public.bookings.deposit_amount IS '預約時收取的訂金（若有）';

-- ============================================================
-- 8. CUSTOMER_PREFERENCES TABLE (顧客偏好設定)
-- ============================================================

CREATE TABLE public.customer_preferences (
  id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  customer_id     UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  preferred_technician_id UUID REFERENCES public.technicians(id),
  notification_enabled BOOLEAN DEFAULT TRUE,
  reminder_hours_before INTEGER DEFAULT 24,
  created_at      TIMESTAMPTZ DEFAULT NOW(),
  updated_at      TIMESTAMPTZ DEFAULT NOW(),
  UNIQUE(customer_id)
);

COMMENT ON TABLE public.customer_preferences IS '顧客的個人偏好與通知設定';

-- ============================================================
-- 9. REVIEWS TABLE (顧客評價)
-- ============================================================

CREATE TABLE public.reviews (
  id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  customer_id     UUID NOT NULL REFERENCES auth.users(id),
  booking_id      UUID NOT NULL REFERENCES public.bookings(id),
  rating          INTEGER NOT NULL CHECK (rating BETWEEN 1 AND 5),
  comment         TEXT,
  created_at      TIMESTAMPTZ DEFAULT NOW()
);

COMMENT ON TABLE public.reviews IS '顧客對服務的评价';

-- ============================================================
-- 10. TRIGGERS: auto-update timestamps
-- ============================================================

CREATE OR REPLACE FUNCTION public.handle_updated_at()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER profiles_updated_at
  BEFORE UPDATE ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION handle_updated_at();

CREATE TRIGGER salons_updated_at
  BEFORE UPDATE ON public.salons
  FOR EACH ROW EXECUTE FUNCTION handle_updated_at();

CREATE TRIGGER technicians_updated_at
  BEFORE UPDATE ON public.technicians
  FOR EACH ROW EXECUTE FUNCTION handle_updated_at();

CREATE TRIGGER services_updated_at
  BEFORE UPDATE ON public.services
  FOR EACH ROW EXECUTE FUNCTION handle_updated_at();

CREATE TRIGGER bookings_updated_at
  BEFORE UPDATE ON public.bookings
  FOR EACH ROW EXECUTE FUNCTION handle_updated_at();

CREATE TRIGGER customer_preferences_updated_at
  BEFORE UPDATE ON public.customer_preferences
  FOR EACH ROW EXECUTE FUNCTION handle_updated_at();

-- ============================================================
-- 11. TRIGGER: 預約時自動標記時段為已預約
-- ============================================================

CREATE OR REPLACE FUNCTION public.handle_booking_insert()
RETURNS TRIGGER AS $$
BEGIN
  UPDATE public.available_slots
  SET is_booked = TRUE
  WHERE id = NEW.slot_id;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER booking_slot_mark
  AFTER INSERT ON public.bookings
  FOR EACH ROW
  WHEN (NEW.status = 'confirmed')
  EXECUTE FUNCTION handle_booking_insert();

-- ============================================================
-- 12. TRIGGER: 取消預約時釋放時段
-- ============================================================

CREATE OR REPLACE FUNCTION public.handle_booking_cancel()
RETURNS TRIGGER AS $$
BEGIN
  IF NEW.status = 'cancelled' AND OLD.status != 'cancelled' THEN
    UPDATE public.available_slots
    SET is_booked = FALSE
    WHERE id = NEW.slot_id;
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER booking_cancel_release
  AFTER UPDATE ON public.bookings
  FOR EACH ROW
  EXECUTE FUNCTION handle_booking_cancel();

-- ============================================================
-- 13. TRIGGER: 新建使用者時自動建立 profile
-- ============================================================

CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER AS $$
BEGIN
  INSERT INTO public.profiles (id, role)
  VALUES (NEW.id, 'customer');
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

-- ============================================================
-- 14. ROW LEVEL SECURITY (RLS)
-- ============================================================

-- Enable RLS on all tables
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.salons ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.technicians ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.services ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.available_slots ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.bookings ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.customer_preferences ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.reviews ENABLE ROW LEVEL SECURITY;

-- ---------- PROFILES ----------

-- 任何人可查看自己的 profile
CREATE POLICY "profiles_view_own"
  ON public.profiles FOR SELECT
  USING (auth.uid() = id);

-- 任何人可更新自己的 profile
CREATE POLICY "profiles_update_own"
  ON public.profiles FOR UPDATE
  USING (auth.uid() = id);

-- ---------- SALONS ----------

-- 所有人可查看活躍店家
CREATE POLICY "salons_view_all"
  ON public.salons FOR SELECT
  USING (is_active = TRUE);

-- 擁有者可更新自己的店家
CREATE POLICY "salons_update_owner"
  ON public.salons FOR UPDATE
  USING (auth.uid() = owner_id);

-- 擁有者可刪除自己的店家
CREATE POLICY "salons_delete_owner"
  ON public.salons FOR DELETE
  USING (auth.uid() = owner_id);

-- ---------- TECHNICIANS ----------

-- 所有人可查看活躍技師
CREATE POLICY "technicians_view_all"
  ON public.technicians FOR SELECT
  USING (is_active = TRUE);

-- 店家擁有者可管理旗下技師
CREATE POLICY "technicians_insert_owner"
  ON public.technicians FOR INSERT
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.salons
      WHERE id = salon_id AND owner_id = auth.uid()
    )
  );

CREATE POLICY "technicians_update_owner"
  ON public.technicians FOR UPDATE
  USING (
    EXISTS (
      SELECT 1 FROM public.salons
      WHERE id = salon_id AND owner_id = auth.uid()
    )
  );

CREATE POLICY "technicians_delete_owner"
  ON public.technicians FOR DELETE
  USING (
    EXISTS (
      SELECT 1 FROM public.salons
      WHERE id = salon_id AND owner_id = auth.uid()
    )
  );

-- ---------- SERVICES ----------

-- 所有人可查看活躍服務
CREATE POLICY "services_view_all"
  ON public.services FOR SELECT
  USING (is_active = TRUE);

-- 店家擁有者可管理旗下服務
CREATE POLICY "services_insert_owner"
  ON public.services FOR INSERT
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.salons
      WHERE id = salon_id AND owner_id = auth.uid()
    )
  );

CREATE POLICY "services_update_owner"
  ON public.services FOR UPDATE
  USING (
    EXISTS (
      SELECT 1 FROM public.salons
      WHERE id = salon_id AND owner_id = auth.uid()
    )
  );

CREATE POLICY "services_delete_owner"
  ON public.services FOR DELETE
  USING (
    EXISTS (
      SELECT 1 FROM public.salons
      WHERE id = salon_id AND owner_id = auth.uid()
    )
  );

-- ---------- AVAILABLE_SLOTS ----------

-- 所有人可查看未預約的時段（顧客需要查看空檔）
CREATE POLICY "slots_view_all"
  ON public.available_slots FOR SELECT
  USING (TRUE);

-- 店家擁有者可新增時段
CREATE POLICY "slots_insert_owner"
  ON public.available_slots FOR INSERT
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.salons
      WHERE id = salon_id AND owner_id = auth.uid()
    )
  );

-- 店家擁有者可更新時段
CREATE POLICY "slots_update_owner"
  ON public.available_slots FOR UPDATE
  USING (
    EXISTS (
      SELECT 1 FROM public.salons
      WHERE id = salon_id AND owner_id = auth.uid()
    )
  );

-- 店家擁有者可刪除時段
CREATE POLICY "slots_delete_owner"
  ON public.available_slots FOR DELETE
  USING (
    EXISTS (
      SELECT 1 FROM public.salons
      WHERE id = salon_id AND owner_id = auth.uid()
    )
  );

-- ---------- BOOKINGS ----------

-- 顧客可查看自己的預約
CREATE POLICY "bookings_view_own"
  ON public.bookings FOR SELECT
  USING (auth.uid() = customer_id);

-- 店家可查看旗下預約
CREATE POLICY "bookings_view_salon"
  ON public.bookings FOR SELECT
  USING (
    EXISTS (
      SELECT 1 FROM public.salons
      WHERE id = salon_id AND owner_id = auth.uid()
    )
  );

-- 顧客可新增預約（只能為自己預約）
CREATE POLICY "bookings_insert_own"
  ON public.bookings FOR INSERT
  WITH CHECK (auth.uid() = customer_id);

-- 顧客可更新自己的預約（如取消）
CREATE POLICY "bookings_update_own"
  ON public.bookings FOR UPDATE
  USING (auth.uid() = customer_id);

-- 店家可更新旗下預約（如確認、完成）
CREATE POLICY "bookings_update_salon"
  ON public.bookings FOR UPDATE
  USING (
    EXISTS (
      SELECT 1 FROM public.salons
      WHERE id = salon_id AND owner_id = auth.uid()
    )
  );

-- 顧客可取消自己的預約
CREATE POLICY "bookings_delete_own"
  ON public.bookings FOR DELETE
  USING (auth.uid() = customer_id);

-- ---------- CUSTOMER_PREFERENCES ----------

-- 顧客可查看自己的偏好設定
CREATE POLICY "prefs_view_own"
  ON public.customer_preferences FOR SELECT
  USING (auth.uid() = customer_id);

-- 顧客可更新自己的偏好設定
CREATE POLICY "prefs_insert_own"
  ON public.customer_preferences FOR INSERT
  WITH CHECK (auth.uid() = customer_id);

CREATE POLICY "prefs_update_own"
  ON public.customer_preferences FOR UPDATE
  USING (auth.uid() = customer_id);

-- ---------- REVIEWS ----------

-- 所有人可查看評價
CREATE POLICY "reviews_view_all"
  ON public.reviews FOR SELECT
  USING (TRUE);

-- 顧客只能評價自己的預約
CREATE POLICY "reviews_insert_own"
  ON public.reviews FOR INSERT
  WITH CHECK (
    auth.uid() = customer_id
    AND EXISTS (
      SELECT 1 FROM public.bookings
      WHERE id = booking_id AND customer_id = auth.uid()
      AND status = 'completed'
    )
  );
