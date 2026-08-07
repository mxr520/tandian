import {createClient} from 'jsr:@supabase/supabase-js'
import Wechatpay, {Formatter, Rsa} from 'npm:wechatpay-axios-plugin@0.9.4'
import ShortUniqueId from 'npm:short-unique-id'

const SUPABASE_URL = Deno.env.get('SUPABASE_URL')!
const SUPABASE_SERVICE_ROLE_KEY = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!
const supabaseAdmin = createClient(SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY)

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type'
}

const generateOrderNo = () => `ORD-${new Date().toISOString().slice(2, 10).replace(/-/g, '')}-${new ShortUniqueId({length: 8}).rnd()}`

async function createWechatPrepay(
  MERCHANT_ID: string,
  MERCHANT_APP_ID: string,
  MCH_CERT_SERIAL_NO: string,
  MCH_PRIVATE_KEY: string,
  WECHAT_PAY_PUBLIC_KEY_ID: string,
  WECHAT_PAY_PUBLIC_KEY: string,
  outTradeNo: string,
  amount: number,
  openid: string,
  notifyUrl: string,
  description: string
) {
  try {
    const wxpay = new Wechatpay({
      mchid: MERCHANT_ID,
      serial: MCH_CERT_SERIAL_NO,
      privateKey: MCH_PRIVATE_KEY,
      certs: {[WECHAT_PAY_PUBLIC_KEY_ID]: WECHAT_PAY_PUBLIC_KEY}
    })

    const {data} = await wxpay.v3.pay.transactions.jsapi.post(
      {
        mchid: MERCHANT_ID,
        appid: MERCHANT_APP_ID,
        description: description || '商品购买',
        out_trade_no: outTradeNo,
        notify_url: notifyUrl,
        amount: {total: Math.round(amount * 100), currency: 'CNY'},
        payer: {openid}
      },
      {headers: {'Wechatpay-Serial': WECHAT_PAY_PUBLIC_KEY_ID}}
    )

    if (data.prepay_id) {
      const nonceStr = Formatter.nonce()
      const timeStamp = '' + Formatter.timestamp()
      const packageStr = 'prepay_id=' + data.prepay_id
      const paySign = Rsa.sign(Formatter.joinedByLineFeed(MERCHANT_APP_ID, timeStamp, nonceStr, packageStr), Rsa.from(MCH_PRIVATE_KEY))
      return {
        success: true,
        paymentParams: {timeStamp, nonceStr, package: packageStr, signType: 'RSA', paySign}
      }
    }
    return {success: false, error: '发起支付失败'}
  } catch (err) {
    console.error(`[WeChatPay ERROR] outTradeNo=${outTradeNo}, error=${err?.message || String(err)}`)
    return {success: false, error: err?.message || String(err)}
  }
}

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') {
    return new Response(null, {headers: corsHeaders})
  }

  try {
    const {dealId, userId, openid, visitDate} = await req.json()

    if (!dealId || !userId || !openid) {
      return new Response(JSON.stringify({success: false, error: '缺少必要参数'}), {
        status: 400,
        headers: {...corsHeaders, 'Content-Type': 'application/json'}
      })
    }

    const {data: deal, error: dealError} = await supabaseAdmin.from('deals').select('*, store:stores(*)').eq('id', dealId).maybeSingle()

    if (dealError || !deal) {
      return new Response(JSON.stringify({success: false, error: '套餐不存在'}), {
        status: 404,
        headers: {...corsHeaders, 'Content-Type': 'application/json'}
      })
    }

    if (deal.stock_remaining <= 0) {
      return new Response(JSON.stringify({success: false, error: '库存不足'}), {
        status: 400,
        headers: {...corsHeaders, 'Content-Type': 'application/json'}
      })
    }

    const orderNo = generateOrderNo()
    const depositAmount = deal.deposit
    const serviceFee = deal.service_fee_rate > 0 && deal.deposit >= 100 ? deal.deposit * deal.service_fee_rate : 0
    const totalAmount = depositAmount

    const {data: order, error: orderError} = await supabaseAdmin
      .from('orders')
      .insert({
        order_no: orderNo,
        user_id: userId,
        deal_id: dealId,
        store_id: deal.store_id,
        openid: openid,
        status: 'pending_payment',
        deposit_amount: depositAmount,
        total_amount: totalAmount,
        service_fee: serviceFee,
        visit_date: visitDate || null
      })
      .select()
      .maybeSingle()

    if (orderError || !order) {
      return new Response(JSON.stringify({success: false, error: '创建订单失败'}), {
        status: 500,
        headers: {...corsHeaders, 'Content-Type': 'application/json'}
      })
    }

    const {error: stockError} = await supabaseAdmin.from('deals').update({stock_remaining: deal.stock_remaining - 1}).eq('id', dealId)

    if (stockError) {
      await supabaseAdmin.from('orders').delete().eq('id', order.id)
      return new Response(JSON.stringify({success: false, error: '库存更新失败'}), {
        status: 500,
        headers: {...corsHeaders, 'Content-Type': 'application/json'}
      })
    }

    const MERCHANT_ID = Deno.env.get('MERCHANT_ID')
    const MERCHANT_APP_ID = Deno.env.get('MERCHANT_APP_ID')
    const MCH_CERT_SERIAL_NO = Deno.env.get('MCH_CERT_SERIAL_NO')
    const MCH_PRIVATE_KEY = Deno.env.get('MCH_PRIVATE_KEY')
    const WECHAT_PAY_PUBLIC_KEY_ID = Deno.env.get('WECHAT_PAY_PUBLIC_KEY_ID')
    const WECHAT_PAY_PUBLIC_KEY = Deno.env.get('WECHAT_PAY_PUBLIC_KEY')

    if (!MERCHANT_ID || !MERCHANT_APP_ID || !MCH_CERT_SERIAL_NO || !MCH_PRIVATE_KEY || !WECHAT_PAY_PUBLIC_KEY_ID || !WECHAT_PAY_PUBLIC_KEY) {
      return new Response(JSON.stringify({success: false, error: '微信支付配置不完整,请联系管理员'}), {
        status: 500,
        headers: {...corsHeaders, 'Content-Type': 'application/json'}
      })
    }

    const notifyUrl = `${SUPABASE_URL}/functions/v1/wechat_payment_callback`
    const description = `${deal.store.name} - ${deal.title}`

    const paymentResult = await createWechatPrepay(
      MERCHANT_ID,
      MERCHANT_APP_ID,
      MCH_CERT_SERIAL_NO,
      MCH_PRIVATE_KEY,
      WECHAT_PAY_PUBLIC_KEY_ID,
      WECHAT_PAY_PUBLIC_KEY,
      orderNo,
      totalAmount,
      openid,
      notifyUrl,
      description
    )

    if (!paymentResult.success) {
      return new Response(JSON.stringify({success: false, error: paymentResult.error}), {
        status: 500,
        headers: {...corsHeaders, 'Content-Type': 'application/json'}
      })
    }

    return new Response(
      JSON.stringify({
        success: true,
        orderId: order.id,
        orderNo: orderNo,
        paymentParams: paymentResult.paymentParams
      }),
      {
        status: 200,
        headers: {...corsHeaders, 'Content-Type': 'application/json'}
      }
    )
  } catch (err) {
    console.error('[CreatePayment ERROR]', err)
    return new Response(JSON.stringify({success: false, error: err?.message || String(err)}), {
      status: 500,
      headers: {...corsHeaders, 'Content-Type': 'application/json'}
    })
  }
})
