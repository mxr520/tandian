const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type'
}

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') {
    return new Response(null, {headers: corsHeaders})
  }

  try {
    const {query, location, radius = 5000, page_num = 0, page_size = 20} = await req.json()

    const INTEGRATIONS_API_KEY = Deno.env.get('INTEGRATIONS_API_KEY')
    if (!INTEGRATIONS_API_KEY) {
      return new Response(JSON.stringify({success: false, error: '缺少API密钥配置'}), {
        status: 500,
        headers: {...corsHeaders, 'Content-Type': 'application/json'}
      })
    }

    const params = new URLSearchParams({
      query: query || '美食',
      location: location || '39.915,116.404',
      ak: 'placeholder',
      radius: radius.toString(),
      radius_limit: 'true',
      scope: '2',
      filter: 'industry_type:cater|sort_name:overall_rating|sort_rule:1',
      page_num: page_num.toString(),
      page_size: page_size.toString()
    })

    const response = await fetch(`https://api.map.baidu.com/place/v3/around?${params.toString()}`, {
      method: 'GET',
      headers: {
        'X-Gateway-Authorization': `Bearer ${INTEGRATIONS_API_KEY}`
      }
    })

    const data = await response.json()

    if (data.status !== 0) {
      return new Response(JSON.stringify({success: false, error: data.message || '地图API调用失败'}), {
        status: 500,
        headers: {...corsHeaders, 'Content-Type': 'application/json'}
      })
    }

    return new Response(JSON.stringify({success: true, data: data.results || []}), {
      status: 200,
      headers: {...corsHeaders, 'Content-Type': 'application/json'}
    })
  } catch (err) {
    console.error('[MapSearch ERROR]', err)
    return new Response(JSON.stringify({success: false, error: err?.message || String(err)}), {
      status: 500,
      headers: {...corsHeaders, 'Content-Type': 'application/json'}
    })
  }
})
