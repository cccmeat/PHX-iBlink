"""Regenerate the original penguin artwork with Pillow. Assets are already included."""
from PIL import Image,ImageDraw
from pathlib import Path
import json
path=Path(__file__).resolve().parents[1]/'Pause'/'Assets.xcassets'
def catalog(where,**k):
    here=path/where
    here.mkdir(exist_ok=True,parents=True)
    (here/'Contents.json').write_text(json.dumps(dict(info=dict(version=1,author="xcode"),**k),indent=2))
    return here
catalog('')
a=Image.new('RGBA',(1000,1000))
d=ImageDraw.Draw(a)
navy='#103145'
white='#fffefa'
yellow='#ffa947'
def oval(x,y,w,h,c):d.ellipse((x-w,y-h,x+w,y+h),fill=c)
oval(500,922,343,43,'#14655738')
for x in [329,671]:oval(x,882,128,53,yellow)
for x,sign in [(186,-1),(814,1)]:
    f=Image.new('RGBA',(380,470))
    ImageDraw.Draw(f).ellipse((100,7,280,460),fill=navy)
    a.alpha_composite(f.rotate(sign*32,resample=Image.Resampling.BICUBIC),(x-190,360))
d.rounded_rectangle((158,78,842,907),radius=339,fill=navy)
oval(500,604,278,270,white)
for x in [378,622]:oval(x,414,155,183,white)
for x in [361,639]:
    d.arc((x-56,362,x+56,462),190,350,fill=navy,width=25)
    oval(x+(-37 if x<500 else 37),492,52,28,'#ffbca3')
d.polygon([(429,445),(500,421),(571,445),(500,500)],fill=yellow)
d.rounded_rectangle((502,580,610,802),44,fill='#059988')
d.rounded_rectangle((200,552,800,663),55,fill='#14bba3')
d.rounded_rectangle((299,560,365,655),26,fill='#a4ebcc')
p=catalog('Penguin.imageset',images=[dict(filename='penguin.png',idiom='universal',scale='1x')])
a.resize((560,560),Image.Resampling.LANCZOS).save(p/'penguin.png')
p=catalog('AppIcon.appiconset',images=[dict(filename='Icon.png',idiom='universal',platform='ios',size='1024x1024')])
icon=Image.new('RGBA',(1024,1024),'#a2e6cf')
icon.alpha_composite(a.resize((896,896),Image.Resampling.LANCZOS),(64,64))
icon.convert('RGB').save(p/'Icon.png')
