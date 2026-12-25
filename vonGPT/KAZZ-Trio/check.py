from PIL import Image,ImageChops
from pathlib import Path
import json
M=json.load(open('manifest.json'))
count=0
for cat in M['cats']:
 for direction in M['directions']:
    frames={}
    for c,b in M['clips'].items():
        fmt=dict(cat=cat,dir=direction)
        sheet=Image.open(b['sheet'].format(**fmt))
        assert sheet.size==(160*len(b['ms']),160)
        frames[c]=[]
        for i in range(len(b['ms'])):
            a=Image.open(b['frames'].format(i=i,**fmt))
            assert a.size==(160,160) and a.mode=='RGBA'
            assert a.tobytes()==sheet.crop((160*i,0,160*i+160,160)).tobytes()
            assert set(a.getchannel('A').tobytes())=={0,255}
            x,y,r,d=a.getbbox()
            assert x>0 and y>0 and r<160
            flight=(c=='jump' and i>=4) or (c=='run' and i in (0,7))
            assert (d<148 if flight else d==148),(c,i,d)
            colors=set(a.getdata()) if not hasattr(a,'get_flattened_data') else set(a.get_flattened_data())
            eyes={'Carlos':(201,229,129,255),'Floki':(120,229,103,255),'Cooky':(255,220,89,255)}
            assert not colors.intersection({(100,237,218,255),(255,213,102,255)})
            closed=c=='sleep' or (c=='doze' and i>=3) or (c in ('blink','loafBlink') and i==2)
            assert colors.intersection(eyes.values())==(set() if closed else {eyes[cat]})
            if c in ('stand','sit','loaf','walk','run'):
                assert sum(n for n,v in a.getcolors() if v==eyes[cat])==64
            frames[c].append(a.tobytes());count+=1
            if c in M['contactsRight']:
                for px in M['contactsRight'][c][i]:
                    if px:assert a.getpixel((px if direction=='R' else 159-px,147))[3],(c,i,px)
    for c,start,end in [('sitDown','stand','sit'),('lieDown','stand','loaf'),('doze','loaf','sleep'),('stretch','stand','stand'),('play','stand','stand'),('blink','sit','sit'),('wink','sit','sit'),('loafBlink','loaf','loaf')]:
        assert frames[c][0]==frames[start][0] and frames[c][-1]==frames[end][0],c
    assert frames['jump'][0]==frames['land'][-1]==frames['stand'][0]
    for c in ('walk','run'):assert len(set(frames[c]))==8
    for i in range(5):
        a=Image.open(f'frames/{cat}/{direction}/play/{i:02}.png').getchannel('A')
        ball=Image.new('L',a.size);ball.paste(Image.open('toy/00.png').getchannel('A'),(148 if direction=='R' else -36,108))
        assert bool(ImageChops.multiply(a,ball).getbbox())==(i==4),(cat,direction,i)
for c,f in M['contactsRight'].items():
 for a,b in zip(f,f[1:]+f[:1]):
    for p,q in zip(a,b):
        if p and q:assert p-q==M['clips'][c]['dx']
for i in range(4):
 a=Image.open(f'toy/{i:02}.png')
 assert a.tobytes()==Image.open('toy/yarn.png').crop((48*i,0,48*i+48,48)).tobytes() and a.getbbox()[3]==44
print(count,'cat frames OK + 4 toy frames')
