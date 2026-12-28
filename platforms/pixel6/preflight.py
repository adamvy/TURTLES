"""Read-only checks for the specific previously tested phone and image."""
import hashlib,json,subprocess,sys
from pathlib import Path
linux=sys.platform=='linux'
if linux:
    from giraffe import android,august,serial,tools
    tool=tools/'fastboot'
    if sys.argv[2:]==['--image-only']: (august if sys.argv[1] in ('wifi-rings','wifi-start','wifi-ca7','wifi-vars','wifi-local','wifi-settled','wifi-receipt','wifi-sliced','wifi-whole','wifi-fast','wifi-piece','wifi-block','wifi-halt','wifi-wake','wifi-banks','wifi-desc','wifi-rom','wifi-board','wifi-cores','wifi-span','wifi-chip','wifi-bars','wifi-enum','wifi-lane','wifi-train','wifi-wl','wifi-rc','wifi-cal','wifi-pma','wifi-power','wifi-active','wifi-pads') else android)()
else:
    prior=json.loads(Path('../b2-inventory/n17.json').read_text())
    assert prior['android_verified'] and prior['return_mode']=='android'
    serial=prior['serial']
    tool=Path.home()/'Library/Android/sdk/platform-tools/fastboot'
def query(*args):
    return subprocess.check_output([tool,*args],text=True,stderr=subprocess.STDOUT,timeout=6)
expected={'wifi-rings':'fd3e254cb923710eff06f54c22d4bad36f1c0f3fec850dcf777126b2672458c7',
          'wifi-start':'4969c1f6b3870e7d047d0dfce2c6cc89caaaf8c03010da17ae6a3f3d8f723945',
          'wifi-ca7':'7153a552c64848285d2ac4c9bdc89de14f9dada76dddea66b77897b3e4e22ed3',
          'wifi-vars':'d90ff4fb080ba0c1c75457231a7a2a96d851247d6b6bc2d08976cdf01f1bc7a3',
          'wifi-local':'7d45d31de180183c09f0855cf4be5ed2d3db12a325d133b8487b3da31e8255d6',
          'wifi-settled':'f8de4534257ab3c2351015a0684c15e9ca7ea97e70035035e6ab7793b3cee535',
          'wifi-receipt':'25d66568f48108afd88f45dd890dedc5195864abf8fc949aed37c4f6ea0c8ec6',
          'wifi-sliced':'63526ef2eca702c238d049a0f59558acb16b5c630b1a26180384ec701b2d6678',
          'wifi-whole':'6499d4abd7fd540b9f84f6f5117dbc9c628ff90844c2b46b326bcd480512dc9d',
          'wifi-fast':'d522416299e165fbdeb61298d654e7d132be8747ab08569ee9b927fcef8f1a26',
          'wifi-piece':'b5b6f2411cfde01bf32c377e83265ded0136e1d73311f355a4402c2a17d394f2',
          'wifi-block':'c812c73ec05ab28c03e3d4f3f180eff9ca6f8f0175632248367687aeddb70fa3',
          'wifi-halt':'d245bf1a9017d398cbd504e5a8b39810bb7070ff0fffb9009a9fb5168aa5a5e8',
          'wifi-wake':'d83c93e8ca86b830095663e1d9e35aafa5ce278033317f155e615ffb41c21439',
          'wifi-banks':'13ec3e63d37a8b7ff5d9eea26211265718b7c5abd00be08c50e403d9e7a7fbda',
          'wifi-desc':'9341a7e535ab35efdcb8c86b131593912657382234b3c338cbdbb1751c6d5799',
          'wifi-rom':'545d01a3c6b2576b572b42342681aeed918648638e421f5ebd7fb3ae2851a4a9',
          'wifi-board':'c008270693f0445f5dc36eaa916fe7881ccd76da09801cd5cb7f4f591d3e231f',
          'wifi-cores':'3571c50f81f98f060303dd7aa2dfff2dd3a61410a624970d020e99eb18453dd3',
          'wifi-span':'92a13707a099bf6008d98e0efeebe28bac059048b1e8b32a75abfafca07f713c',
          'wifi-chip':'03ef3b6bba884100a0c02be220ec7c98160d582f49c90ae8024dd4795934290a',
          'wifi-bars':'87474a32a5f717c176e8db58755fc1edaf9a5b9c83d9f29107487ec29acda267',
          'wifi-enum':'7b48ac911aa6a21f73a4e94320148686ad1129bc4a4704dd8974bf3b929be3c6',
          'wifi-lane':'d9f833a17a07a8b536370393d690608d7f7de46cba1a028580c8c67538170c2e',
          'wifi-train':'01835ff8e68698b2e7ca5eb2bbd5c3d4401bf5f571ebe61c6473b78c2d2ff1d8',
          'wifi-wl':'98890105175e828168efe3d3a9b129efc072bea970678e09cfaa5153ab105551',
          'wifi-rc':'43ee0ee36cd9575c8c10de93754125fa794c051fe6d751f78079f0b32f385f05',
          'wifi-cal':'fe77e105f9e73ccf435ba3d62c687e899d7591cc2116ad76b09da11978ab5ebc',
          'wifi-pma':'9aa45f40aff823246a2706f783b84cd8b90965058f36a16ee185758b08d289eb',
          'wifi-power':'6d32da7735bc466ab0215a11a0771615fcc77d7670f618ac4280f9b57e26e5c6',
          'wifi-active':'946c251433f3cf4640a138ae64d3f55c95f74c40cd749dc97f4e69afb5817625',
          'wifi-pads':'ea1e74646c9659dd4f875bd125b9642074d7a3bc4695a55a370fed421d5dc63f',
          'wifi-parents':'6ba8fb8103ba21985567b84457950b6558ef8d74a92aed317bad20ee6534f47b',
          'wifi-hub':'c7f2ca3536583b60d907dfc10490eb8d918ce0705b06c84b9014d7d0261d6279',
          'wifi-mode':'4335983ccf1b829ee88c67030c8fc5da04f4ff036e739248124ffd1b4bf8b9ae',
          'ip-usb':'f8fb6d5657e87fd5ab5788f174cd9424d1981494972accdf9a63365157781e3c',
          'wifi-live':'f84ea1c2298749ac60884aef5960c5c88500a6874812c529f17e664dfe9bd173',
          'console':'686bc6ad18ee7214c4e0526f19aab886167f60d26c0c30fc9c1a944c971043f3',
          'lean':'3207df9dca70d1391838c1671b3aa1189a2a9ba3efc097cc0d5e854623329f62',
          'measure':'adc1930299f42c4c62216415b91ea8576a7634ecdce6c5d00a218c515626bdc7',
          'timed':'866cde43d82281167a2c59fb708712b35a5912a81a1ce04986e6748a08482913',
          'persist':'cfd6cafa3da483ee68da75254c67f8ba665ce47e4c2ebc84dec4d2165166bcdc',
          'idle':'8ba7877f3d73bf7da31314d918d230a744e2a2e6bc89db39cabb04803439000d',
          'rearm':'9fad774ec10a311736f221637461ae36aa22554c83088f6ba215485d59bda471',
          'ordered':'dc105e0e01f8cd3ff88dab729935323d9e5a7851f80559d9cd2e59b6529881f5',
          'claim':'2878492d2153ce73517db0d8acc7604a375ec00c155c344db5a898dce83121f7',
          'wifi-fault':'ac73316210fcee429cfe42d718623f8eed0b4718e753fd3f180fa791d357ed27',
          'wifi-route':'eab0fe505f8a5a30020ef0093f7da953bb208e8faf08298a5997a3b3a13e7754',
          'wifi-root':'2ecfde44af3acddd67b1d6d2ebe8d14722626c05b74b4336f22852e0e0a9d364',
          'wifi-stage':'4984144b85db46a17bb027eb8782c0891a182df05a2b26505aaa5299bdbe6faa',
          'wifi-pmu':'33f82313c38f40e8ae4c47e47a4a944e6511eb7c6ebb8234efcd6f18b57ff8ba',
          'wifi-perst':'c7cab677b86cd9de47275c363205cff162a613501ae68aa540a0dacbb0e3d9a2',
          'wifi-hold':'8853ce6aa1d1f99575de872a7ca62c2edd12fa483e054a2e1b261ea1486b190a',
          'wifi-clock':'2d882b18e93fef138b003917402f6232735a7aff42522a0eb70d26af86a8c257',
          'wifi-dt':'55efba4bc00f8b45fff2360e56ef4966ece130d77fa786334ce0bb4ca6480415',
          'prompt':'74e22458d7961028cb5a32de4d301ead3955d4f795f18da497079ba29193564d',
          'longlink':'26572574e5e843bb649a0d8b70b668d94d87cdb6d56ebbb670b3c739db411888',
          'link':'4f72a0fcc784c8ad8e9b2a38c25729a729e5778d1672773d882aab9d587df726',
          'ep0d':'7d2d5dde0287c8ce971865379cfe08de48f3e556adccac71efa10338439d3a21',
          'ep0c':'c8caa278431ea89c8f99d66cbc624b6d31345dec048bf315d340bd2fff45d4f3',
          'ep0b':'4c2e37b739b38b614560fbc20761a63585eb931477202513fc02384620b7b507',
          'ep0':'d733cafb8fa81b30e876388be408319c7fe25ef6f05f057363777a2c2a49bd30',
          'receive2':'8438a095251e5ef7533d23b09a489297f88a272fd8adc2d760d5a56157de22dc',
          'receive':'066afcb25990a126b1aba32089aed29558a00a144a71237801d6c8fa4cfbad6b',
          'free-page':'ec3d108d7f6413780666923d498c00c52e8fa76846b572178068513d03cfffcc',
          'usb-page2':'6cf1d8b572604185cf117f77a35aa432a0f7c02ccc3f7f89afc0d79d1297681a',
          'usb-page':'410f9b44b1821f79c4904ec7dfb0a8e5de1cc837c25e52a477debe90d2b8296d',
          'usb-reset':'a55c9645915693c90a41dedded009244d149573d6992e23af2c58d3bf7fcdcbf',
          'first-light':'a7c94074a257775ea4c185fd24ac1170f623cdfac7612144aaa3c7cebb4c9cb3'}
assert __debug__
image_only=sys.argv[2:]==["--image-only"]
assert not sys.argv[2:] or image_only
name=sys.argv[1] if len(sys.argv)>1 else 'first-light'
assert name in expected
img=Path('out',name+'.img').read_bytes()
compact=Path('evidence',name+'.compact') if name in ('console','wifi-live','wifi-mode','wifi-hub','wifi-parents','wifi-rings','wifi-start','wifi-ca7','wifi-vars','wifi-local','wifi-settled','wifi-receipt','wifi-sliced','wifi-whole','wifi-fast','wifi-piece','wifi-block','wifi-halt','wifi-wake','wifi-banks','wifi-desc','wifi-rom','wifi-board','wifi-cores','wifi-span','wifi-chip','wifi-bars','wifi-enum','wifi-lane','wifi-train','wifi-wl','wifi-rc','wifi-cal','wifi-pma','wifi-power','wifi-active','wifi-pads','ip-usb') else Path('out/boot.img')
assert img.startswith(compact.read_bytes())
assert hashlib.sha256(img).hexdigest()==expected[name]
if image_only: sys.exit(0)
assert query('devices').split()==[serial,'fastboot']
required={'product':'oriole','is-userspace':'no','version-bootloader':'slider-16.2-13291547',
          'current-slot':'b','unlocked':'yes','secure':'yes','battery-soc-ok':'yes',
          'snapshot-update-status':'none','slot-count':'2','slot-successful:b':'yes',
          'slot-unbootable:b':'no'}
if linux:
    required.update({'current-slot':'a','slot-successful:a':'yes','slot-unbootable:a':'no',
                     'version-baseband':'g5123b-145971-250328-B-13284995'})
    if name in ('wifi-rings','wifi-start','wifi-ca7','wifi-vars','wifi-local','wifi-settled','wifi-receipt','wifi-sliced','wifi-whole','wifi-fast','wifi-piece','wifi-block','wifi-halt','wifi-wake','wifi-banks','wifi-desc','wifi-rom','wifi-board','wifi-cores','wifi-span','wifi-chip','wifi-bars','wifi-enum','wifi-lane','wifi-train','wifi-wl','wifi-rc','wifi-cal','wifi-pma','wifi-power','wifi-active','wifi-pads'): required['current-slot']='b'
partition='partition-size:boot_'+required['current-slot']
for k in [*required,partition,'max-download-size']:
    rows=[s.removeprefix('(bootloader) ') for s in query('-s',serial,'getvar',k).splitlines()]
    value,=[s[len(k)+1:].strip() for s in rows if s.startswith(k+':')]
    print(k,value,flush=True)
    if k in required:
        assert value==required[k]
    elif k==partition:
        assert int(value,0)==67108864
    else:
        assert int(value,0)>=67108864
print('PASS')
