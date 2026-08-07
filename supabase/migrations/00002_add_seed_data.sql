-- 插入示例商家数据
INSERT INTO stores (name, category, district, address, lat, lng, rating, phone, operating_hours, is_featured) VALUES
('瑞福轩茶餐厅', 'restaurant', '朝阳区', '朝阳区建国路88号', 39.9042, 116.4074, 4.8, '010-12345678', '10:00-22:00', true),
('祥云火锅', 'hotpot_bbq', '海淀区', '海淀区中关村大街1号', 39.9869, 116.3109, 4.9, '010-23456789', '11:00-23:00', true),
('吉祥烘焙坊', 'bakery_drink', '东城区', '东城区王府井大街100号', 39.9139, 116.4074, 4.7, '010-34567890', '08:00-21:00', true),
('瑞意小吃', 'snack_fastfood', '西城区', '西城区西单北大街50号', 39.9139, 116.3668, 4.6, '010-45678901', '09:00-20:00', false),
('祥和日料', 'restaurant', '朝阳区', '朝阳区三里屯路19号', 39.9369, 116.4477, 4.8, '010-56789012', '11:30-22:00', true),
('瑞雪冰室', 'bakery_drink', '海淀区', '海淀区五道口华清嘉园', 39.9926, 116.3387, 4.5, '010-67890123', '10:00-22:00', false);

-- 插入套餐数据
INSERT INTO deals (store_id, title, description, original_price, deposit, min_jumiao_level, min_fans_count, platform_required, available_times, stock_total, stock_remaining, is_vip_full_refund, service_fee_rate) 
SELECT 
  id,
  CASE 
    WHEN name = '瑞福轩茶餐厅' THEN '双人精选套餐'
    WHEN name = '祥云火锅' THEN '四人豪华火锅套餐'
    WHEN name = '吉祥烘焙坊' THEN '下午茶双人套餐'
    WHEN name = '瑞意小吃' THEN '特色小吃拼盘'
    WHEN name = '祥和日料' THEN '寿司刺身套餐'
    WHEN name = '瑞雪冰室' THEN '网红饮品套餐'
  END,
  CASE 
    WHEN name = '瑞福轩茶餐厅' THEN '包含招牌菜2份+主食2份+饮料2杯'
    WHEN name = '祥云火锅' THEN '包含锅底+肉类拼盘+蔬菜拼盘+小料'
    WHEN name = '吉祥烘焙坊' THEN '包含蛋糕2份+咖啡2杯+小食拼盘'
    WHEN name = '瑞意小吃' THEN '包含5种特色小吃+饮料1杯'
    WHEN name = '祥和日料' THEN '包含寿司拼盘+刺身拼盘+味增汤'
    WHEN name = '瑞雪冰室' THEN '包含网红饮品2杯+甜品2份'
  END,
  CASE 
    WHEN name = '瑞福轩茶餐厅' THEN 188.00
    WHEN name = '祥云火锅' THEN 368.00
    WHEN name = '吉祥烘焙坊' THEN 128.00
    WHEN name = '瑞意小吃' THEN 68.00
    WHEN name = '祥和日料' THEN 258.00
    WHEN name = '瑞雪冰室' THEN 88.00
  END,
  CASE 
    WHEN name = '瑞福轩茶餐厅' THEN 188.00
    WHEN name = '祥云火锅' THEN 368.00
    WHEN name = '吉祥烘焙坊' THEN 128.00
    WHEN name = '瑞意小吃' THEN 68.00
    WHEN name = '祥和日料' THEN 258.00
    WHEN name = '瑞雪冰室' THEN 88.00
  END,
  CASE 
    WHEN name IN ('瑞福轩茶餐厅', '吉祥烘焙坊', '瑞意小吃', '瑞雪冰室') THEN 'lv1'::jumiao_level
    WHEN name = '祥和日料' THEN 'lv2'::jumiao_level
    WHEN name = '祥云火锅' THEN 'lv3'::jumiao_level
  END,
  CASE 
    WHEN name IN ('瑞福轩茶餐厅', '吉祥烘焙坊', '瑞意小吃', '瑞雪冰室') THEN 0
    WHEN name = '祥和日料' THEN 100
    WHEN name = '祥云火锅' THEN 500
  END,
  '小红书/大众点评',
  '周一至周日 11:00-20:00',
  50,
  FLOOR(RANDOM() * 30 + 10)::INTEGER,
  true,
  CASE WHEN name IN ('瑞意小吃', '瑞雪冰室') THEN 0.00 ELSE 0.18 END
FROM stores;