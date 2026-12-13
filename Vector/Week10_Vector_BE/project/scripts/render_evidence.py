from pathlib import Path
import json
from PIL import Image,ImageDraw,ImageFont
root=Path(__file__).resolve().parents[1]
font=ImageFont.truetype('/System/Library/Fonts/AppleSDGothicNeo.ttc',23)
heading=ImageFont.truetype('/System/Library/Fonts/Menlo.ttc',25)
def render(folder,name,title,lines):
 folder.mkdir(parents=True,exist_ok=True);wrapped=[]
 for line in lines:
  while len(line)>104:wrapped.append(line[:104]);line='    '+line[104:]
  wrapped.append(line)
 im=Image.new('RGB',(1450,max(650,175+len(wrapped)*30)),'#111827');draw=ImageDraw.Draw(im)
 draw.text((35,30),title,font=heading,fill='#f9fafb');draw.text((35,83),'Actual execution evidence | fixture repositories, not live MySQL / not Postman',font=font,fill='#fbbf24')
 for i,line in enumerate(wrapped):draw.text((35,145+i*30),line,font=font,fill='#fca5a5' if ('FAIL' in line or 'rejected' in line) else '#e5e7eb')
 im.save(folder/name)
eight=root.parent.parent/'Week08_BE';nine=root.parent
for e in json.loads((eight/'evidence/requests-responses.json').read_text()):
 if e['name']=='rollback_setup':continue
 req=e['request'];lines=[req['method']+' '+req['path'],'Authorization: Bearer [REDACTED]','REQUEST']+json.dumps(req.get('body'),ensure_ascii=False,indent=2).splitlines()+['','HTTP '+str(e['response']['status']),'RESPONSE']+json.dumps(e['response']['body'],ensure_ascii=False,indent=2).splitlines()
 render(eight/'screenshots',e['name']+'.png','Week08 BE | '+e['name'],lines)
source=(root/'src/movielog/favorites.service.ts').read_text().splitlines();start=next(i for i,s in enumerate(source) if 'record(memberId' in s)
render(eight/'screenshots','09_transaction_code.png','Week08 BE | transaction implementation',['두 저장 중 하나라도 실패하면 전체를 롤백해 불완전한 영화 기록을 방지합니다.','']+[f'{i+1:03}  {line}' for i,line in enumerate(source) if i>=start])
for log,name,title in [('restored-tests-passed.log','05_tests_passed.png','Week09 BE | unit + integration tests passed'),('duplicate-check-removed.log','06_duplicate_check_removed_failure.png','Week09 BE | intentional mutation failure')]:
 lines=[s for s in (root.parent/'evidence'/log).read_text().splitlines() if 'ExperimentalWarning' not in s and 'trace-warnings' not in s]
 render(nine/'screenshots',name,title,lines)
print('Generated 9 backend08 report/code images and 2 backend09 Jest evidence images.')
