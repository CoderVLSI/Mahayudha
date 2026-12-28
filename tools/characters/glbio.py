"""Minimal GLB reader (numpy): load() -> (json, binary), acc() -> array, joints() -> bind matrices by bone name."""
import json,struct,numpy as np
CT={5120:np.int8,5121:np.uint8,5122:np.int16,5123:np.uint16,5125:np.uint32,5126:np.float32}
NC={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}
def load(f):
    b=open(f,'rb').read(); n=struct.unpack('<I',b[12:16])[0]; j=json.loads(b[20:20+n]); return j,b[28+n:]
def acc(j,B,i):
    a=j['accessors'][i];v=j['bufferViews'][a['bufferView']];t=CT[a['componentType']];c=NC[a['type']];o=v.get('byteOffset',0)+a.get('byteOffset',0);s=v.get('byteStride',0);sz=np.dtype(t).itemsize*c
    if s and s!=sz: r=np.frombuffer(B,np.uint8)[o:o+s*(a['count']-1)+sz];r=np.stack([r[k*s:k*s+sz] for k in range(a['count'])]).tobytes();x=np.frombuffer(r,t)
    else: x=np.frombuffer(B,t,a['count']*c,o)
    return x.reshape(-1,c) if c>1 else x
def joints(j,B):
    s=j['skins'][0];m=acc(j,B,s['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1)
    return {j['nodes'][n]['name']:np.linalg.inv(m[k])for k,n in enumerate(s['joints'])}
