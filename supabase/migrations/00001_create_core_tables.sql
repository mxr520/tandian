-- 创建枚举类型
CREATE TYPE user_role AS ENUM ('user', 'admin');
CREATE TYPE jumiao_level AS ENUM ('lv1', 'lv2', 'lv3', 'lv4', 'lv5');
CREATE TYPE store_category AS ENUM ('bakery_drink', 'restaurant', 'hotpot_bbq', 'snack_fastfood');
CREATE TYPE order_status AS ENUM ('pending_payment', 'pending_visit', 'pending_upload', 'pending_review', 'completed', 'rejected', 'cancelled', 'refunded');
CREATE TYPE note_status AS ENUM ('pending', 'approved', 'rejected');
CREATE TYPE coupon_type AS ENUM ('free_order', 'note_delay', 'deposit_discount');
CREATE TYPE refund_status AS ENUM ('pending_review', 'processing', 'completed', 'closed', 'abnormal');

-- 用户资料表
CREATE TABLE profiles (
  id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  phone TEXT,
  nickname TEXT,
  avatar_url TEXT,
  xiaohongshu_level INTEGER DEFAULT 0,
  dianping_level INTEGER DEFAULT 0,
  fans_count INTEGER DEFAULT 0,
  jumiao_level jumiao_level DEFAULT 'lv1',
  cat_coins NUMERIC(12,2) DEFAULT 0,
  total_cat_coins NUMERIC(12,2) DEFAULT 0,
  points INTEGER DEFAULT 0,
  invite_code TEXT UNIQUE,
  inviter_id UUID REFERENCES profiles(id),
  vip_expire_date TIMESTAMPTZ,
  is_vip_continuous BOOLEAN DEFAULT false,
  role user_role DEFAULT 'user',
  openid TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- 商家表
CREATE TABLE stores (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name TEXT NOT NULL,
  category store_category NOT NULL,
  district TEXT,
  address TEXT,
  lat NUMERIC(10,7),
  lng NUMERIC(10,7),
  rating NUMERIC(2,1) DEFAULT 5.0,
  cover_image TEXT,
  phone TEXT,
  operating_hours TEXT,
  is_available BOOLEAN DEFAULT true,
  is_featured BOOLEAN DEFAULT false,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- 套餐表
CREATE TABLE deals (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  store_id UUID NOT NULL REFERENCES stores(id) ON DELETE CASCADE,
  title TEXT NOT NULL,
  description TEXT,
  original_price NUMERIC(10,2) NOT NULL,
  final_price NUMERIC(10,2) DEFAULT 0,
  deposit NUMERIC(10,2) NOT NULL,
  min_jumiao_level jumiao_level DEFAULT 'lv1',
  min_fans_count INTEGER DEFAULT 0,
  platform_required TEXT,
  available_times TEXT,
  stock_total INTEGER DEFAULT 0,
  stock_remaining INTEGER DEFAULT 0,
  advance_days INTEGER DEFAULT 1,
  image_urls TEXT[],
  is_active BOOLEAN DEFAULT true,
  is_vip_full_refund BOOLEAN DEFAULT false,
  service_fee_rate NUMERIC(4,2) DEFAULT 0.18,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- 订单表
CREATE TABLE orders (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  order_no TEXT UNIQUE NOT NULL,
  user_id UUID NOT NULL REFERENCES profiles(id),
  deal_id UUID NOT NULL REFERENCES deals(id),
  store_id UUID NOT NULL REFERENCES stores(id),
  openid TEXT NOT NULL,
  status order_status DEFAULT 'pending_payment',
  deposit_amount NUMERIC(10,2) NOT NULL,
  total_amount NUMERIC(10,2) NOT NULL,
  service_fee NUMERIC(10,2) DEFAULT 0,
  refund_amount NUMERIC(10,2) DEFAULT 0,
  visit_date DATE,
  wechat_transaction_id TEXT,
  version INTEGER DEFAULT 0,
  paid_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- 笔记表
CREATE TABLE notes (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  order_id UUID NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
  user_id UUID NOT NULL REFERENCES profiles(id),
  note_url TEXT NOT NULL,
  screenshot_url TEXT,
  status note_status DEFAULT 'pending',
  review_reason TEXT,
  reviewed_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- 退款表
CREATE TABLE refunds (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  refund_no TEXT UNIQUE,
  order_id UUID NOT NULL REFERENCES orders(id),
  user_id UUID NOT NULL REFERENCES profiles(id),
  initiated_by TEXT DEFAULT 'user',
  status refund_status DEFAULT 'pending_review',
  refund_amount NUMERIC(12,2) NOT NULL,
  reason TEXT,
  wechat_refund_id TEXT,
  version INTEGER DEFAULT 0,
  completed_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- 邀请记录表
CREATE TABLE invitations (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  inviter_id UUID NOT NULL REFERENCES profiles(id),
  invitee_id UUID NOT NULL REFERENCES profiles(id),
  cat_coins_reward NUMERIC(10,2) DEFAULT 0,
  is_valid BOOLEAN DEFAULT false,
  rewarded_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

-- 券包表
CREATE TABLE coupons (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES profiles(id),
  coupon_type coupon_type NOT NULL,
  discount_amount NUMERIC(10,2),
  expire_date TIMESTAMPTZ,
  is_used BOOLEAN DEFAULT false,
  used_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

-- VIP订阅表
CREATE TABLE vip_subscriptions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES profiles(id),
  order_no TEXT UNIQUE NOT NULL,
  openid TEXT NOT NULL,
  subscription_type TEXT NOT NULL,
  amount NUMERIC(10,2) NOT NULL,
  start_date TIMESTAMPTZ NOT NULL,
  end_date TIMESTAMPTZ NOT NULL,
  is_continuous BOOLEAN DEFAULT false,
  wechat_transaction_id TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

-- 图片存储桶
INSERT INTO storage.buckets (id, name, public) 
VALUES ('app-a6sxq7dxepz5_images', 'app-a6sxq7dxepz5_images', true);

-- 存储桶策略
CREATE POLICY "Anyone can upload images" ON storage.objects
  FOR INSERT TO authenticated
  WITH CHECK (bucket_id = 'app-a6sxq7dxepz5_images');

CREATE POLICY "Anyone can view images" ON storage.objects
  FOR SELECT TO public
  USING (bucket_id = 'app-a6sxq7dxepz5_images');

-- 创建辅助函数
CREATE OR REPLACE FUNCTION is_admin(uid UUID)
RETURNS BOOLEAN LANGUAGE SQL SECURITY DEFINER AS $$
  SELECT EXISTS (
    SELECT 1 FROM profiles p
    WHERE p.id = uid AND p.role = 'admin'::user_role
  );
$$;

-- 生成邀请码函数
CREATE OR REPLACE FUNCTION generate_invite_code()
RETURNS TEXT LANGUAGE plpgsql AS $$
DECLARE
  code TEXT;
BEGIN
  LOOP
    code := UPPER(SUBSTRING(MD5(RANDOM()::TEXT) FROM 1 FOR 8));
    EXIT WHEN NOT EXISTS (SELECT 1 FROM profiles WHERE invite_code = code);
  END LOOP;
  RETURN code;
END;
$$;

-- 用户注册触发器
CREATE OR REPLACE FUNCTION handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER SET search_path = public
AS $$
DECLARE
  user_count INT;
BEGIN
  SELECT COUNT(*) INTO user_count FROM profiles;
  
  INSERT INTO public.profiles (id, phone, role, openid, invite_code)
  VALUES (
    NEW.id,
    NEW.phone,
    CASE WHEN user_count = 0 THEN 'admin'::public.user_role ELSE 'user'::public.user_role END,
    COALESCE((NEW.raw_user_meta_data->>'openid')::TEXT, NULL),
    generate_invite_code()
  );
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS on_auth_user_confirmed ON auth.users;
CREATE TRIGGER on_auth_user_confirmed
  AFTER UPDATE ON auth.users
  FOR EACH ROW
  WHEN (OLD.confirmed_at IS NULL AND NEW.confirmed_at IS NOT NULL)
  EXECUTE FUNCTION handle_new_user();

-- RLS策略
ALTER TABLE profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE stores ENABLE ROW LEVEL SECURITY;
ALTER TABLE deals ENABLE ROW LEVEL SECURITY;
ALTER TABLE orders ENABLE ROW LEVEL SECURITY;
ALTER TABLE notes ENABLE ROW LEVEL SECURITY;
ALTER TABLE refunds ENABLE ROW LEVEL SECURITY;
ALTER TABLE invitations ENABLE ROW LEVEL SECURITY;
ALTER TABLE coupons ENABLE ROW LEVEL SECURITY;
ALTER TABLE vip_subscriptions ENABLE ROW LEVEL SECURITY;

-- Profiles策略
CREATE POLICY "Admins have full access to profiles" ON profiles
  FOR ALL TO authenticated USING (is_admin(auth.uid()));

CREATE POLICY "Users can view their own profile" ON profiles
  FOR SELECT TO authenticated USING (auth.uid() = id);

CREATE POLICY "Users can update their own profile" ON profiles
  FOR UPDATE TO authenticated USING (auth.uid() = id)
  WITH CHECK (role IS NOT DISTINCT FROM (SELECT role FROM profiles WHERE id = auth.uid()));

-- Stores策略
CREATE POLICY "Anyone can view stores" ON stores
  FOR SELECT TO public USING (true);

CREATE POLICY "Admins can manage stores" ON stores
  FOR ALL TO authenticated USING (is_admin(auth.uid()));

-- Deals策略
CREATE POLICY "Anyone can view deals" ON deals
  FOR SELECT TO public USING (true);

CREATE POLICY "Admins can manage deals" ON deals
  FOR ALL TO authenticated USING (is_admin(auth.uid()));

-- Orders策略
CREATE POLICY "Users can view their own orders" ON orders
  FOR SELECT TO authenticated USING (auth.uid() = user_id);

CREATE POLICY "Users can create orders" ON orders
  FOR INSERT TO authenticated WITH CHECK (auth.uid() = user_id);

CREATE POLICY "Admins can view all orders" ON orders
  FOR SELECT TO authenticated USING (is_admin(auth.uid()));

-- Notes策略
CREATE POLICY "Users can view their own notes" ON notes
  FOR SELECT TO authenticated USING (auth.uid() = user_id);

CREATE POLICY "Users can create notes" ON notes
  FOR INSERT TO authenticated WITH CHECK (auth.uid() = user_id);

CREATE POLICY "Admins can view all notes" ON notes
  FOR SELECT TO authenticated USING (is_admin(auth.uid()));

-- Refunds策略
CREATE POLICY "Users can view their own refunds" ON refunds
  FOR SELECT TO authenticated USING (auth.uid() = user_id);

CREATE POLICY "Users can create refunds" ON refunds
  FOR INSERT TO authenticated WITH CHECK (auth.uid() = user_id);

CREATE POLICY "Admins can view all refunds" ON refunds
  FOR SELECT TO authenticated USING (is_admin(auth.uid()));

-- Invitations策略
CREATE POLICY "Users can view their invitations" ON invitations
  FOR SELECT TO authenticated USING (auth.uid() = inviter_id OR auth.uid() = invitee_id);

CREATE POLICY "Users can create invitations" ON invitations
  FOR INSERT TO authenticated WITH CHECK (auth.uid() = inviter_id);

-- Coupons策略
CREATE POLICY "Users can view their own coupons" ON coupons
  FOR SELECT TO authenticated USING (auth.uid() = user_id);

CREATE POLICY "Users can create coupons" ON coupons
  FOR INSERT TO authenticated WITH CHECK (auth.uid() = user_id);

-- VIP Subscriptions策略
CREATE POLICY "Users can view their own subscriptions" ON vip_subscriptions
  FOR SELECT TO authenticated USING (auth.uid() = user_id);

CREATE POLICY "Users can create subscriptions" ON vip_subscriptions
  FOR INSERT TO authenticated WITH CHECK (auth.uid() = user_id);

CREATE POLICY "Admins can view all subscriptions" ON vip_subscriptions
  FOR SELECT TO authenticated USING (is_admin(auth.uid()));