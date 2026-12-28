"""Minimal GLB reader/writer (numpy): load() -> (json, binary), acc() -> array, joints() -> bind matrices by bone name, Writer -> file."""
import json,struct,numpy as np
CT={5120:np.int8,5121:np.uint8,5122:np.int16,5123:np.uint16,5125:np.uint32,5126:np.float32}
NC={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}
def load(f):
    b=open(f,'rb').read(); n=struct.unpack('<I',b[12:16])[0]; j=json.loads(b[20:20+n]); return j,b[28+n:]
def _raw(j,B,d,count,comps):
    v=j['bufferViews'][d['bufferView']];return np.frombuffer(B,CT[d['componentType']],count*comps,v.get('byteOffset',0)+d.get('byteOffset',0)).reshape(count,comps)
def acc(j,B,i):
    a=j['accessors'][i]
    if 'sparse' in a:
        n=NC[a['type']];s=a['sparse'];x=np.zeros((a['count'],n),CT[a['componentType']])
        if 'bufferView' in a: x[:]=_raw(j,B,a,a['count'],n)
        x[_raw(j,B,s['indices'],s['count'],1).ravel()]=_raw(j,B,dict(s['values'],componentType=a['componentType']),s['count'],n)
        return x
    v=j['bufferViews'][a['bufferView']];t=CT[a['componentType']];c=NC[a['type']];o=v.get('byteOffset',0)+a.get('byteOffset',0);s=v.get('byteStride',0);sz=np.dtype(t).itemsize*c
    if s and s!=sz: r=np.frombuffer(B,np.uint8)[o:o+s*(a['count']-1)+sz];r=np.stack([r[k*s:k*s+sz] for k in range(a['count'])]).tobytes();x=np.frombuffer(r,t)
    else: x=np.frombuffer(B,t,a['count']*c,o)
    return x.reshape(-1,c) if c>1 else x
def joints(j,B):
    s=j['skins'][0];m=acc(j,B,s['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1)
    return {j['nodes'][n]['name']:np.linalg.inv(m[k])for k,n in enumerate(s['joints'])}


class Writer:
    """Collects accessors and writes a GLB."""
    def __init__(self): self.j={'asset':{'version':'2.0','generator':'mahayudha tools'},'accessors':[],'bufferViews':[]};self.b=bytearray()
    def add(self,x,type_,target=None,minmax=False):
        x=np.ascontiguousarray(x);self.b+=b'\0'*(-len(self.b)%4);v={'buffer':0,'byteOffset':len(self.b),'byteLength':x.nbytes}
        if target: v['target']=target
        self.b+=x.tobytes();self.j['bufferViews'].append(v)
        a={'bufferView':len(self.j['bufferViews'])-1,'componentType':{np.dtype(t):c for c,t in CT.items()}[x.dtype],'count':len(x),'type':type_}
        if minmax: y=x.reshape(len(x),-1);a['min']=y.min(0).tolist();a['max']=y.max(0).tolist()
        self.j['accessors'].append(a);return len(self.j['accessors'])-1
    def prim(self,P,N,I,mat,uv=None,J=None,W=None,morph=None):
        f=lambda x:np.asarray(x,np.float32);at={'POSITION':self.add(f(P),'VEC3',34962,True),'NORMAL':self.add(f(N),'VEC3',34962)}
        if uv is not None: at['TEXCOORD_0']=self.add(f(uv),'VEC2',34962)
        if J is not None: at['JOINTS_0']=self.add(np.asarray(J,np.uint8),'VEC4',34962);at['WEIGHTS_0']=self.add(f(W),'VEC4',34962)
        p={'attributes':at,'indices':self.add(np.asarray(I,np.uint32).ravel(),'SCALAR',34963),'material':mat}
        if morph is not None: p['targets']=[{'POSITION':self.add(f(morph),'VEC3',34962,True)}]
        return p
    def save(self,path):
        self.b+=b'\0'*(-len(self.b)%4);self.j['buffers']=[{'byteLength':len(self.b)}];t=json.dumps(self.j,separators=(',',':')).encode();t+=b' '*(-len(t)%4)
        open(path,'wb').write(struct.pack('<4sII',b'glTF',2,28+len(t)+len(self.b))+struct.pack('<I4s',len(t),b'JSON')+t+struct.pack('<I4s',len(self.b),b'BIN\0')+self.b)
