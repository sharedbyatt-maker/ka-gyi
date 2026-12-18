from playwright.sync_api import sync_playwright
import pathlib,time,datetime
base=pathlib.Path('server/public')
now=int(time.time())
def mock(route):
 r=route.request
 path=r.url.split('http://localhost/')[-1]
 if not path.startswith('api/'):
  f=base/path
  if f.is_file():return route.fulfill(path=f,headers={"Content-Security-Policy":"default-src 'self'; frame-ancestors 'none'; form-action 'self'; base-uri 'none'"})
  return route.abort()
 if path.endswith('login'):return route.fulfill(json={'ttl':900,'token':'test'})
 if path.endswith('list'):
  data=r.post_data_json
  rows=[dict(id=str(i),active=i!=3,email='sample.business@example.org',reference='TEST123456789',amount=12500,provider=['WavePay','KBZPay'][i%2],created=now-i*49000) for i in range(6)]
  return route.fulfill(json=dict(rows=rows if not data.get('email') else [],more=False,now=now,totals=dict(today=12500,count=5,total=62500),play=dict(count=1),configuration=dict(mail=True,sales=True,provider='Brevo',signing=True,play=False),daily=[dict(day=datetime.datetime.utcfromtimestamp(now+23400-i*86400).date().isoformat(),amount=a) for i,a in enumerate([12500,25000,12500,0,12500,0,0])],methods=[dict(provider='KBZPay',count=2,amount=25000),dict(provider='WavePay',count=3,amount=37500)]))
 return route.fulfill(json={'ok':True})
pathlib.Path("screens").mkdir(exist_ok=True)
errors=[]
with sync_playwright() as p:
 b=p.chromium.launch(executable_path='/usr/bin/google-chrome',args=['--no-sandbox'])
 for w in (1366,390,320):
  page=b.new_page(viewport=dict(width=w,height=900));page.set_default_timeout(9000)
  page.on('pageerror',lambda e:errors.append(str(e)));page.on('console',lambda m:errors.append(m.text[:140]) if m.type=='error' else None)
  page.route('**/*',mock);page.goto('http://localhost/admin.html')
  def shot(s):
   name='screens/'+s+str(w)+'.png'
   page.screenshot(path=name)
   print(s,w,page.evaluate('document.documentElement.scrollWidth'))
   assert page.evaluate("document.documentElement.scrollWidth") <= w
  page.evaluate('document.fonts.ready')
  assert page.evaluate("""document.fonts.check('16px KaGyiMyanmar','က')""")
  shot('login')
  page.fill('#key','mock');page.fill('#mfa','234567');page.click('#signin');page.wait_for_selector('#sales')
  shot('main')
  # Hold a refresh indefinitely. Navigation and the editor must work offline.
  pending=[]
  page.route('**/api/admin/list',lambda route:pending.append(route))
  with page.expect_request('**/api/admin/list'):
   page.click('#refresh')
  assert page.locator('#refresh').get_attribute('aria-busy')=='true'
  page.evaluate("""() => {
    for (const target of ['payments','setup','overview','payments']) {
      document.querySelector('[data-page="'+target+'"]').click();
      if (document.querySelector('nav [aria-current=page]').dataset.page!==target)
        throw Error('Navigation waited for the network');
    }
    document.querySelector('#add').click();
    if (!document.querySelector('#editor').open) throw Error('Editor blocked');
  }""")
  page.click('#close')
  assert len(pending)==1
  pending[0].abort()
  page.unroute('**/api/admin/list')
  page.click('nav [data-page=overview]')
  page.click('#all');page.wait_for_selector('#search');shot('pay')
  page.fill('#filter','unknown');page.press('#filter','Enter');page.wait_for_selector('#empty');page.click('#clear')
  page.click('nav [data-page=setup]');page.wait_for_selector('#services')
  page.click('#add');page.fill('[name=email]','test@example.org');page.fill('[name=deviceCode]','KG-1234-5678');page.fill('[name=amount]','12500');page.fill('[name=reference]','WRONG!');assert not page.locator('[name=reference]').evaluate('e=>e.checkValidity()');page.fill('[name=reference]','TEST-2027');page.check('[name=confirmed]');page.on('dialog',lambda d:d.accept());page.click('#activate');page.wait_for_selector('#editor',state='hidden')
  page.get_by_text("Approve device · 0/3").first.click()
  assert page.locator('[name=email]').get_attribute('readonly') is not None
  page.fill('[name=deviceCode]','KG-3456-5678');page.check('[name=confirmed]');page.click('#activate');page.wait_for_selector('#editor',state='hidden')
  page.click('#exit');page.wait_for_selector('#login');assert page.locator('tbody tr').count()==0
  page.close()
 b.close()
 assert not errors,errors
