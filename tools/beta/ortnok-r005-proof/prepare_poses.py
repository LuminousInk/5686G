"""Exact source-space poses for the existing native morph witness."""
import numpy as np,json,pathlib,sys
p=np.load('ortnok-exact-source-decoded.npz',allow_pickle=False)
allp=np.concatenate([p['body_positions'][189],p['head_attached_positions'][189]])
u=2/float(np.ptp(allp[:,2]));floor=float(allp[:,2].min());C=np.array([[0,1,0],[0,0,1],[1,0,0]])
frames=[189]+sorted((set(range(189,207))|set(range(156,161))|set(range(31,62)))-{189})
assert len(frames)==54
d={}
for n in ('body','head'):
 src=p['body_positions'] if n=='body' else p['head_attached_positions'];v=src[frames][:,p[n+'_split_vertex_orig']]
 d[n]=((v-[0,0,floor])@C.T*u).astype("f4").tolist()
pathlib.Path(sys.argv[1]).write_text(json.dumps(d,separators=(',',':')))

pathlib.Path(sys.argv[1]).with_name('frames.json').write_text(json.dumps(frames))
