# recipe.py <dir of foz.py output> : describe compute pipelines for replay.c
import sys, json, glob, base64, os
D=sys.argv[1]
def load(tag,key):
    r={}
    for f in glob.glob('%s/%d_*.json'%(D,tag)):
        j=json.loads(open(f,'rb').read().split(b'\0')[0])
        r.update(j.get(key,{}))
    return r
sets=load(2,'setLayouts'); pls=load(3,'pipelineLayouts'); cps=load(7,'computePipelines')
for h,p in sorted(cps.items()):
    st=p['stage']; spv='%s/%s.spv'%(D,st['module'])
    if not os.path.exists(spv): continue
    req=0
    for n in st.get('pNext',[]) or []:
        if 'requiredSubgroupSize' in n: req=n['requiredSubgroupSize']
    print('P',h,spv,st['name'],req,st.get('flags',0))
    pl=pls.get(p['layout'],{'pushConstantRanges':[],'setLayouts':[]})
    for i,s in enumerate(pl['setLayouts']):
        print('L',i)
        for b in sets.get(s,{}).get('bindings',[]): print('S',i,b['binding'],b['descriptorType'],b['descriptorCount'])
    print('C',max([r['offset']+r['size'] for r in pl['pushConstantRanges']] or [0]))
    si=st.get('specializationInfo')
    if si:
        print('D',base64.b64decode(si['data']).hex())
        for m in si['mapEntries']: print('M',m['constantID'],m['offset'],m['size'])
    print('E')
