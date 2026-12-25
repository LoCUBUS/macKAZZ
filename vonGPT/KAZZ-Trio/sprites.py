"""KAZZ · animation source. Run with Python 3.10+ and Pillow in this directory."""
from PIL import Image,ImageDraw,ImageFilter
import json,math
from pathlib import Path
clips={}
def clip(name,ms,loop=False,step=0):
    clips[name]=dict(ms=ms,loop=loop,dx=step,sheet='sheets/{cat}/{dir}/'+name+'.png',frames='frames/{cat}/{dir}/'+name+'/{i:02}.png')
clip('stand',[1000])
clip('walk',[100]*8,True,8)
clip('run',[60]*8,True,20)
clip('sitDown',[85,70,65,65,75,90,120])
clip('sit',[1000])
clip('blink',[45,55,80,55,45])
clip('wink',[65,65,175,65,65])
clip('lieDown',[80,70,70,75,80,95,120])
clip('loaf',[1000])
clip('loafBlink',[50,70,110,70,50])
clip('doze',[140,170,170,190,230,260])
clip('sleep',[1000])
clip('stretch',[90,75,85,110,350,120,100,80,90])
clip('play',[90,85,115,55,60,65,90,100])
clips['play']['event']=dict(frame=4,name='hit',ballCenterRight=[172,132],ballCenterLeft=[-12,132])
clip('jump',[80,70,65,55,55,55,55,55,55,55,55,55])
clip('land',[55,75,90,110])
black='#120f1c'
def layer():return Image.new('RGBA',(40,40))
def edge(im,a):
    k=Image.new('RGBA',im.size,black)
    k.putalpha(a.getchannel('A').filter(ImageFilter.MaxFilter(3)))
    im.alpha_composite(k);im.alpha_composite(a)
def spline(points,n=32):
    for i in range(n+1):
        p=points;t=i/n
        while len(p)>1:p=[tuple((1-t)*x+t*y for x,y in zip(a,b)) for a,b in zip(p,p[1:])]
        yield tuple(map(round,p[0]))
def catframe(cat,left,c,i):
    tab=cat!='Floki'
    fur,shade,light,band,chin=('#aba6a0','#79747a','#d2c8b7','#48434b','#ffe5c4') if tab else ('#2b2b39','#20202c','#535368','#181725','#3c3c4c')
    if cat=='Cooky':
        fur,shade,light,band,chin='#8fa9ce','#607aa6','#c1d9ee','#314671','#edf4ff'
    im=layer()
    def mix(a,b,t):return round(a+(b-a)*t)
    sit=i/6 if c=='sitDown' else int(c in ('sit','wink','blink'))
    lie=i/6 if c=='lieDown' else int(c in ('loaf','loafBlink','doze','sleep'))
    nap=i/5 if c=='doze' else int(c=='sleep')
    stretch=min(i,8-i)/4 if c=='stretch' else 0
    play=[0,.25,.5,.75,1,.75,.4,0][i] if c=='play' else 0
    s=max(play,stretch)
    hx,hy=15+round(sit),27+round(4*max(sit,lie)-s)
    sx,sy=25-round(3*sit)+round(s),27+round(-4*sit+4*lie+4*s)
    bob=0;air=0
    feet=[(14,35),(19,35),(25,35),(30,35)]
    if c=='walk':
        hy+=[0,1,0,0][i%4];sy+=[0,0,0,1][i%4]
        feet=[(x+[4,2,0,-2,-4,-3,0,3][j],35-[0,0,0,0,0,2,3,2][j]) for x,j in zip([15,16,26,27],[(i+2)%8,(i+6)%8,i,(i+4)%8])]
    if c=='run':
        hy,sy=[(25,25),(26,27),(26,29),(25,28),(26,26),(28,25),(27,24),(25,24)][i]
        hx+=[-1,-1,0,1,2,1,0,-1][i]
        feet=[a[i] for a in [
        [(6,29),(9,31),(15,32),(20,32),(20,35),(15,35),(10,35),(7,32)],
        [(9,30),(13,31),(18,32),(23,33),(22,34),(20,35),(15,35),(10,33)],
        [(35,29),(32,35),(27,35),(22,35),(20,31),(23,30),(28,29),(33,28)],
        [(32,30),(35,33),(32,35),(27,35),(23,32),(20,30),(24,28),(29,27)]]]
    if c=='jump':
        air=[0,0,0,0,4,8,11,12,12,10,7,4][i]
        hy+=[0,2,4,0,-1,-1,0,0,0,0,-1,-1][i]-air
        sy+=[0,2,4,-3,-3,-2,-1,0,0,1,2,2][i]-air
        if i>=3:
            feet=[(11,35-air),(15,35-air),(31,31-air),(34,30-air)]
            if i>=5:feet=[(8+i-5,hy+5),(12+i-5,hy+6),(35-max(0,i-8)*2,sy+3+max(0,i-8)),(31-max(0,i-8)*2,sy+4+max(0,i-8))]
    if c=='land':
        hy+=[0,3,2,0][i];sy+=[3,4,2,0][i]
        if not i:feet=[(12,33),(16,34),(28,35),(33,35)]
    if lie or sit or s:
        target=[(17,35),(20,35),(22,35),(26,35)] if sit else [(16,35),(20,35),(26,35),(30,35)] if lie else [(14,35),(19,35),(34,35),(30,35)]
        feet=[(mix(x,u,max(lie,sit,s)),35) for (x,y),(u,v) in zip(feet,target)]
    if play:feet[2]=[(25,35),(25,33),(26,31),(31,31),(36,33),(33,34),(29,34),(25,35)][i]
    if c in ("walk","stand","sitDown","lieDown","play","stretch","jump","land"):
        lift=round(2*(1-max(sit,lie,s)))
        if c=="jump":lift=[2,1,0,0]+[0]*8;lift=lift[i]
        if c=="land":lift=[0,0,1,2][i]
        hy-=lift;sy-=lift
    if play:sy-=round(3*play)
    # Tail follows the pelvis
    a=layer();d=ImageDraw.Draw(a)
    wave=round(2*math.sin(math.pi*i/4)) if c in ('walk','run') else 0
    up=[(hx,hy),(5,hy),(10,hy-15),(5+wave,hy-12)]
    low=[(hx,hy),(10,35),(4,36),(5,31)]
    flat=[(hx,hy),(9,hy-4),(7,hy+1),(3,hy+wave)]
    t=max(sit,lie)
    if c=='run' or (c=='jump' and i>=3):up=flat
    if c=='jump' and i in (1,2):up=[(hx,hy),(6,hy),(8,hy-10),(4,hy-10)]
    for j,(x,y) in enumerate(spline([tuple(mix(u,v,t) for u,v in zip(p,q)) for p,q in zip(up,low)])):
        d.rectangle((x-1,y-1,x+1,y+1),band if tab and j%10<4 else fur)
    edge(im,a)
    def leg(k,a):
        d=ImageDraw.Draw(a);x,y=feet[k];back=k<2
        u,v=(hx,hy) if back else (sx,sy)
        col=shade if k%2 else fur
        knee=(round((u+x)/2)+(2 if back else -1),round((v+y)/2))
        d.line([(u,v),knee,(x-1,y-1)],col,3)
        d.rectangle((x-1,y-1,x+1,y),col)
        if tab:d.line((knee[0]-1,knee[1],knee[0]+1,knee[1]),band)
        if not k%2:d.line((x,y,x+1,y),light)
    for k in (1,3):
        a=layer();leg(k,a);edge(im,a)
    a=layer();d=ImageDraw.Draw(a)
    for k in (0,2):leg(k,a)
    for j,(x,y) in enumerate(spline([(hx,hy),(sx,sy)])):
        d.ellipse((x-5,y-4,x+4,y+4),fur)
    d.line((hx-2,hy-4,sx-2,sy-4),light)
    if tab:
        for j in ((0,.33,.66,1) if cat=='Cooky' else (0,.4,.8)):
            x=mix(hx,sx,j);y=mix(hy,sy,j)
            d.line((x-1,y-4,x-2,y-1-(cat=="Cooky")),band,2)
        d.line((hx-4,hy+1,hx-2,hy+1),band)
    if sit>.4 or lie>.5:
        d.arc((hx-4,hy-1,hx+4,35),270,365,band)
    if sit>.5:
        d.line((24,30,24,35),black)
        d.polygon([(20,24),(26,24),(24,29),(23,29)],chin)
    edge(im,a)
    if sit>.7:ImageDraw.Draw(im).line((24,30,24,36),black)
    # Face, local origin at nose
    X=sx+3-round(3*sit+nap);Y=sy-4+round(2*s+5*nap)
    if c=="jump":Y=max(12,Y)
    if play:Y-=round(2*play)
    face=layer();d=ImageDraw.Draw(face)
    rows=['x...........x','xx.........xx','xpxx.....xxpx','xppxxxxxxxppx','xpxxxxxxxxxpx','xxxxxxxxxxxxx','xxxxxxxxxxxxx','xxxxxxxxxxxxxxx','xxxxxxxxxxxxxxx','xxxxxxxxxxxxxxx','xxxxxxxxxxxxx','xxxxxxxxxxx','xxxxxxx']
    for r,row in enumerate(rows):
        for j,z in enumerate(row):
            if z!='.':d.point((X+j-len(row)//2,Y+r-9),fur if z=='x' else '#ef9995')
    def line(x,y,u,v,col):d.line((X+x,Y+y,X+u,Y+v),col)
    if tab:
        for x in (-2,0,2):line(x,-6,x,-4 if x==0 else -5,band)
        for m in (-1,1):
            line(7*m,-1,5*m,-1,band);line(6*m,1,5*m,1,band)
        d.ellipse((X-2,Y,X+4,Y+3),chin)
    else:
        line(-3,-6,0,-6,light);line(-4,-5,-3,-5,light)
    off=0 if sit>=.8 or lie else 1
    for m in (-1,1):
        x=off+m*3
        state=2 if nap>=.6 else 1 if nap>.1 else 0
        if c in ('blink','loafBlink','wink') and (c!='wink' or m==-1):state=[0,1,2,1,0][i]
        iris={'Carlos':'#c9e581','Floki':'#78e567','Cooky':'#ffdc59'}[cat]
        if state==2:line(x-1,-1,x+1,-1,black if tab else '#9896af')
        else:
            line(x-1,-2+state,x-1,-1,iris);line(x,-2+state,x,-1,black)
    line(off,0,off,0,'#a55350' if tab else '#de9092')
    for m in (-1,1):line(off+m,1,off+m,1,black)
    edge(im,face)
    if play:
        paw=layer();leg(2,paw);edge(im,paw)
    if left:im=im.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
    return im.resize((160,160),0),feet
def save(im,path):
    Path(path).parent.mkdir(exist_ok=True,parents=True);im.save(path)
if __name__=='__main__':
    contacts={}
    for cat in ['Carlos','Floki','Cooky']:
        for direction in ['R','L']:
            for c,b in clips.items():
                sheet=Image.new('RGBA',(160*len(b['ms']),160))
                for i in range(len(b['ms'])):
                    im,f=catframe(cat,direction=='L',c,i)
                    fmt=dict(i=i,cat=cat,dir=direction)
                    save(im,b['frames'].format(**fmt));sheet.paste(im,(160*i,0))
                    if cat=='Carlos' and direction=='R' and b['dx']:contacts.setdefault(c,[]).append([x*4+2 if y==35 else None for x,y in f])
                save(sheet,b['sheet'].format(**fmt))
    ball=Image.new('RGBA',(192,48))
    for i in range(4):
        a=layer();d=ImageDraw.Draw(a)
        d.ellipse((2,2,9,9),'#ff705a')
        for x in range(2,10):
            for y in range(2,10):
                if a.getpixel((x,y))[3] and (x+y+i)%4==0:d.point((x,y),'#bd3949')
        d.line((4,3,5,3),'#ffccb0')
        o=layer();edge(o,a);o=o.crop((0,0,12,12)).resize((48,48),0)
        ball.paste(o,(48*i,0));save(o,f'toy/{i:02}.png')
    save(ball,'toy/yarn.png')
    json.dump(dict(size=[160,160],pivot=[80,148],cats=['Carlos','Floki','Cooky'],directions=['R','L'],clips=clips,contactsRight=contacts,toy=dict(sheet='toy/yarn.png',size=[48,48],pivot=[24,44],count=4)),open('manifest.json','w'),indent=2)
