# 祥瑞探店 · 探店返现 H5

一个探店返现平台的 H5 应用:用户浏览商家探店套餐、抢单下单、到店探店后发布笔记全额返押金。

**线上地址**:https://xiangrui-tandian.netlify.app

## 技术架构

- **前端**:单文件 `index.html`(原生 HTML/JS + TailwindCSS CDN),"现代东方美食志"设计风格,响应式(手机全屏 / 电脑居中卡片)
- **后端**:[Supabase](https://supabase.com)(PostgreSQL 数据库 + 认证 + 行级安全策略 RLS)
- **托管**:Netlify(前端静态托管)

## 目录结构

```
├── index.html                    # 前端(整个应用,单文件)
└── supabase/
    ├── config.toml               # Supabase 项目配置
    ├── migrations/               # 数据库建表脚本
    │   ├── 00001_create_core_tables.sql   # 9张表 + 触发器 + RLS 策略
    │   └── 00002_add_seed_data.sql        # 演示商家/套餐数据
    └── functions/                # Edge Functions(微信登录/支付/地图,当前 H5 未启用)
```

## 功能

- 免登录浏览:商家列表、人气榜、分类筛选、商家详情、套餐详情
- 用户名+密码注册/登录(注册含昵称、手机号)
- 下单:选探店日期 → 确认订单 → 押金下单(订单存入数据库)
- 我的订单:查看、核销、退款(状态实时同步数据库)
- 瑞友团(邀请)、会员、商家入驻等页面

## 本地预览

前端是纯静态单文件,直接用浏览器打开 `index.html` 即可;或起个静态服务器:

```bash
python3 -m http.server 8080
# 打开 http://localhost:8080
```

## 配置说明

前端顶部 `<script>` 内配置了 Supabase 连接:

```js
const SUPABASE_URL  = 'https://<你的项目>.supabase.co';
const SUPABASE_ANON = '<anon public key>';   // 可公开,防护靠数据库 RLS 策略
```

> anon key 是设计上允许公开的前端密钥,真正的数据安全由数据库的行级安全策略(RLS)保障。

## 部署

- **前端**:将 `index.html` 上传到任意静态托管(Netlify / Vercel / Cloudflare Pages)
- **后端**:在 Supabase 项目中执行 `supabase/migrations/` 下的 SQL 建表

## 后续规划

- [ ] 商家/套餐接入真实后台管理
- [ ] 接入微信支付(需企业营业执照)
- [ ] 自定义域名 + ICP 备案(面向国内正式运营)
