import {createClient} from 'jsr:@supabase/supabase-js'
import {Aes} from 'npm:wechatpay-axios-plugin@0.9.4'

const SUPABASE_URL = Deno.env.get('SUPABASE_URL')!
const SUPABASE_SERVICE_ROLE_KEY = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!
const supabaseAdmin = createClient(SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY)

async function decryptTradeState(
  MCH_API_V3_KEY: string,
  associatedData: string,
  nonce: string,
  ciphertext: string
): Promise<{tradeState: string; outTradeNo: string; transactionId: string; totalAmount: number}> {
  const plaintext = await Aes.AesGcm.decrypt(ciphertext, MCH_API_V3_KEY, nonce, associatedData)
  const obj = JSON.parse(plaintext)
  return {
    tradeState: obj.trade_state === 'SUCCESS' ? 'SUCCESS' : 'OTHERS',
    outTradeNo: obj.out_trade_no ?? '',
    transactionId: obj.transaction_id ?? '',
    totalAmount: obj.amount?.total ? obj.amount.total / 100 : 0
  }
}

Deno.serve(async (req) => {
  try {
    const body = await req.json()
    const {resource} = body

    if (!resource) {
      return new Response(JSON.stringify({code: 'FAIL', message: '缺少resource'}), {
        status: 400,
        headers: {'Content-Type': 'application/json'}
      })
    }

    const MCH_API_V3_KEY = Deno.env.get('MCH_API_V3_KEY')
    if (!MCH_API_V3_KEY) {
      return new Response(JSON.stringify({code: 'FAIL', message: '缺少API密钥配置'}), {
        status: 500,
        headers: {'Content-Type': 'application/json'}
      })
    }

    const {tradeState, outTradeNo, transactionId, totalAmount} = await decryptTradeState(
      MCH_API_V3_KEY,
      resource.associated_data,
      resource.nonce,
      resource.ciphertext
    )

    if (tradeState !== 'SUCCESS') {
      return new Response(JSON.stringify({code: 'SUCCESS', message: '非成功状态'}), {
        status: 200,
        headers: {'Content-Type': 'application/json'}
      })
    }

    const {data: order, error: orderError} = await supabaseAdmin.from('orders').select('*').eq('order_no', outTradeNo).maybeSingle()

    if (orderError || !order) {
      return new Response(JSON.stringify({code: 'FAIL', message: '订单不存在'}), {
        status: 404,
        headers: {'Content-Type': 'application/json'}
      })
    }

    if (order.status !== 'pending_payment') {
      return new Response(JSON.stringify({code: 'SUCCESS', message: '订单已处理'}), {
        status: 200,
        headers: {'Content-Type': 'application/json'}
      })
    }

    if (Math.abs(order.total_amount - totalAmount) > 0.01) {
      return new Response(JSON.stringify({code: 'FAIL', message: '金额不匹配'}), {
        status: 400,
        headers: {'Content-Type': 'application/json'}
      })
    }

    const {error: updateError} = await supabaseAdmin
      .from('orders')
      .update({
        status: 'pending_visit',
        wechat_transaction_id: transactionId,
        paid_at: new Date().toISOString(),
        updated_at: new Date().toISOString()
      })
      .eq('order_no', outTradeNo)
      .eq('status', 'pending_payment')

    if (updateError) {
      console.error('[PaymentCallback ERROR] 更新订单失败:', updateError)
      return new Response(JSON.stringify({code: 'FAIL', message: '更新订单失败'}), {
        status: 500,
        headers: {'Content-Type': 'application/json'}
      })
    }

    return new Response(JSON.stringify({code: 'SUCCESS', message: '处理成功'}), {
      status: 200,
      headers: {'Content-Type': 'application/json'}
    })
  } catch (err) {
    console.error('[PaymentCallback ERROR]', err)
    return new Response(JSON.stringify({code: 'FAIL', message: err?.message || String(err)}), {
      status: 500,
      headers: {'Content-Type': 'application/json'}
    })
  }
})
