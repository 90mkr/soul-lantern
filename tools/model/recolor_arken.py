# 아르켄(Hunyuan) 텍스처 색 보정 + GLB 다시 묶기 (이슈 #33, 12-04 팀장님 「색상만 고쳐줘」)
# 쓰는 법: python3 recolor_arken.py 입력.glb 출력.glb 아이보리_밝기 아이보리_채도 보라_배율
# 확정값(v1): 0.45 0.62 0.75
#  ① 밝고 옅은 보라 → 원화의 아이보리·샌드 베이지(색상 38°)로 (색상환은 360을 넘어 돌려 초록을 거치지 않음)
#  ② 나머지 보라 채도 × 보라_배율
#  ③ 금속: 금 장식만 남기고 천은 0.25배, 거칠기 올림 (은색 번들거림 제거)
#  ④ 텍스처 4096 → 2048
import json,struct,io,sys
import numpy as np
from PIL import Image
src,dst=sys.argv[1],sys.argv[2]
IV_V=float(sys.argv[3]); IV_S=float(sys.argv[4]); PMUL=float(sys.argv[5]); SIZE=2048
d=open(src,'rb').read()
n=struct.unpack('<I',d[12:16])[0]; j=json.loads(d[20:20+n]); bin0=20+n+8
binlen=struct.unpack('<I',d[20+n:24+n])[0]; B=d[bin0:bin0+binlen]
def img(i):
    bv=j['bufferViews'][j['images'][i]['bufferView']]; o=bv.get('byteOffset',0)
    return Image.open(io.BytesIO(B[o:o+bv['byteLength']])).convert('RGB')
mat=j['materials'][0]; ib=mat['pbrMetallicRoughness']['baseColorTexture']['index']; imr=mat['pbrMetallicRoughness']['metallicRoughnessTexture']['index']
src_b=j['textures'][ib]['source']; src_mr=j['textures'][imr]['source']; src_n=j['textures'][mat['normalTexture']['index']]['source']
base=img(src_b).resize((SIZE,SIZE),Image.LANCZOS)
hsv=np.asarray(base.convert('HSV')).astype(np.float32)/255.0
H,S,V=hsv[...,0]*360,hsv[...,1],hsv[...,2]
purple=(H>235)&(H<315)
gold=(H>15)&(H<55)&(S>0.30)&(V>0.35)
w=np.clip((V-IV_V)/0.12,0,1)*np.clip((IV_S-S)/0.12,0,1)
w=np.where(purple,w,0)
H2=np.mod(H+w*((38+360)-H),360)
S2=np.where(w>0,S*(1-w)+(0.13+0.10*(1-V))*w,S)
S2=np.where(purple&(w<0.5),S2*PMUL,S2)
V2=np.where(w>0,np.minimum(1,V*(1-w)+(V*1.04+0.03)*w),V)
out=np.stack([H2/360,S2,V2],-1)
nb=Image.fromarray((np.clip(out,0,1)*255).astype(np.uint8),'HSV').convert('RGB')
mr=np.asarray(img(src_mr).resize((SIZE,SIZE),Image.LANCZOS)).astype(np.float32)
mr[...,2]=np.where(gold,mr[...,2],mr[...,2]*0.25)
mr[...,1]=np.where(gold,mr[...,1],np.maximum(mr[...,1],150))
nmr=Image.fromarray(np.clip(mr,0,255).astype(np.uint8))
nn=img(src_n).resize((SIZE,SIZE),Image.LANCZOS)
print('ivory px %.1f%%  gold %.1f%%' % (100*(w>0.5).mean(),100*gold.mean()))
newimg={src_b:nb,src_mr:nmr,src_n:nn}
newB=bytearray()
img_bv={j['images'][i]['bufferView']:i for i in range(len(j['images']))}
for bi,bv in enumerate(j['bufferViews']):
    if bi in img_bv:
        bio=io.BytesIO(); newimg[img_bv[bi]].save(bio,'PNG',optimize=True); data=bio.getvalue()
    else:
        o=bv.get('byteOffset',0); data=B[o:o+bv['byteLength']]
    while len(newB)%4: newB+=b'\0'
    bv['byteOffset']=len(newB); bv['byteLength']=len(data); newB+=data
while len(newB)%4: newB+=b'\0'
j['buffers'][0]['byteLength']=len(newB)
js=json.dumps(j,separators=(',',':')).encode()
while len(js)%4: js+=b' '
tot=12+8+len(js)+8+len(newB)
o=open(dst,'wb'); o.write(struct.pack('<4sII',b'glTF',2,tot)); o.write(struct.pack('<I4s',len(js),b'JSON')); o.write(js); o.write(struct.pack('<I4s',len(newB),b'BIN\0')); o.write(newB); o.close()
print('wrote',dst,tot//1024,'KB')
