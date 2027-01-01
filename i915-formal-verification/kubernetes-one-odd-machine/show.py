#!/usr/bin/env python3
# 4 small stories. Each asks real Kubernetes to place a pod which fits.
import json,subprocess,sys,time
def k(*a,inp=None):
    p=subprocess.run(['kubectl',*a],input=inp,capture_output=True,text=True)
    if p.returncode: sys.exit('kubectl '+' '.join(a)+': '+p.stderr)
    return p.stdout
def apply(*o): k('apply','-f','-',inp=json.dumps({'apiVersion':'v1','kind':'List','items':list(o)}))
def node(n): return {'apiVersion':'v1','kind':'Node','metadata':{'name':n,'labels':{'kubernetes.io/hostname':n}},'status':{'allocatable':{'cpu':'64','memory':'512Gi','pods':'110'},'capacity':{'cpu':'64','memory':'512Gi','pods':'110'},'conditions':[{'type':'Ready','status':'True','reason':'x','message':'x','lastHeartbeatTime':None,'lastTransitionTime':None}]}}
def cls(n): return {'apiVersion':'resource.k8s.io/v1','kind':'DeviceClass','metadata':{'name':n},'spec':{'selectors':[{'cel':{'expression':f"device.driver == '{n}'"}}]}}
def val(v): return {'int':v} if isinstance(v,int) else {'string':v}
def sl(n,drv,devs): return {'apiVersion':'resource.k8s.io/v1','kind':'ResourceSlice','metadata':{'name':f"{n}-{drv.split('.')[0]}"},'spec':{'driver':drv,'nodeName':n,'pool':{'name':n,'generation':1,'resourceSliceCount':1},'devices':[{'name':d,'attributes':{'x.example.com/'+a:val(v) for a,v in at.items()}} for d,at in devs]}}
def claim(n,reqs,cons): return {'apiVersion':'resource.k8s.io/v1','kind':'ResourceClaim','metadata':{'name':n,'namespace':'default'},'spec':{'devices':{'requests':reqs,'constraints':cons}}}
def pod(n,c=None,sel=None):
    s={'containers':[{'name':'c','image':'x','resources':{'claims':[{'name':'g'}]}}],'resourceClaims':[{'name':'g','resourceClaimName':c or n}]}
    if sel: s['nodeSelector']={'kubernetes.io/hostname':sel}
    return {'apiVersion':'v1','kind':'Pod','metadata':{'name':n,'namespace':'default'},'spec':s}
def where(n,secs=8):
    for _ in range(secs*4):
        p=json.loads(k('get','pod',n,'-o','json'))
        if p['spec'].get('nodeName'): return p['spec']['nodeName']
        time.sleep(.25)
    return None
def why(n):
    ev=json.loads(k('get','events','-o','json'))['items']
    m=[e.get('message') or e.get('note') for e in ev if (e.get('involvedObject') or {}).get('name')==n]
    return m[-1] if m else '(no event)'
def got(c):
    a=json.loads(k('get','resourceclaim',c,'-o','json')).get('status',{}).get('allocation')
    return ', '.join(f"{r['request']}={r['device']}" for r in a['devices']['results']) if a else 'nothing'
def tell(n,c=None):
    w=where(n)
    print(f"   -> runs on {w}: {got(c or n)}" if w else f"   -> WAITS. Reason: {why(n)}"); return w
G,N='gpu.example.com','nic.example.com'
ALL=lambda n,d:{'name':n,'exactly':{'deviceClassName':d,'allocationMode':'All'}}
CNT=lambda n,d,c=1:{'name':n,'exactly':{'deviceClassName':d,'allocationMode':'ExactCount','count':c}}
same=lambda a:[{'matchAttribute':'x.example.com/'+a}]
print('Kubernetes',json.loads(k('version','-o','json'))['serverVersion']['gitVersion'])
apply(cls(G),cls(N))
print('\n1. 5 machines with 4 GPUs each. In machine-1 somebody put 1 GPU of another model.')
ns=[f'machine-{i}' for i in range(1,6)]
apply(*[node(n) for n in ns])
apply(*[sl(n,G,[(f'gpu-{g}',{'model':'B300' if not(n=='machine-1' and g==3) else 'A30'}) for g in range(4)]) for n in ns])
time.sleep(2)
print('   Pod: "all GPUs of a machine, all of same model". Machines 2 to 5 fit.')
apply(claim('train',[ALL('gpus',G)],same('model')),pod('train'))
if not tell('train'):
    print('   Now I close machine-1 for new pods (kubectl cordon machine-1):')
    k('cordon','machine-1'); tell('train')
print('\n2. 2 equal machines, each with 1 GPU and 2 network cards. GPU and card-1 sit on same PCIe root, card-0 does not.')
for n in ('small-a','small-b'):
    apply(node(n)); apply(sl(n,G,[('gpu-0',{'root':1})]),sl(n,N,[('card-0',{'root':0}),('card-1',{'root':1})]))
time.sleep(1)
print('   Pod A on small-a: "1 network card, all GPUs, all on same root". Card-1 and gpu-0 fit.')
apply(claim('card-first',[CNT('card',N),ALL('gpus',G)],same('root')),pod('card-first',sel='small-a')); tell('card-first')
print('   Pod B on small-b: same wish, but its GPU line is written above its card line.')
apply(claim('gpu-first',[ALL('gpus',G),CNT('card',N)],same('root')),pod('gpu-first',sel='small-b')); tell('gpu-first')
print('\n3. 1 machine with 2 GPUs on different roots, and a pod with a plan B.')
apply(node('two')); apply(sl('two',G,[('gpu-0',{'root':0}),('gpu-1',{'root':1})])); time.sleep(1)
print('   Pod: "best: all GPUs on same root. If that is not possible: 1 GPU". Plan B fits.')
apply(claim('plan-b',[{'name':'gpus','firstAvailable':[{'name':'best','deviceClassName':G,'allocationMode':'All'},{'name':'one','deviceClassName':G,'allocationMode':'ExactCount','count':1}]}],same('root')),pod('plan-b',sel='two')); tell('plan-b')
print('\n4. 1 machine with 40 GPU slices, 3 machines with 4 GPUs each. 1 claim may hold at most 32 devices.')
M='slice.example.com'
apply(cls(M),node('sliced'),*[node(f'plain-{i}') for i in range(1,4)])
apply(sl('sliced',M,[(f'gpu-{g}',{'model':'A30'}) for g in range(40)]),*[sl(f'plain-{i}',M,[(f'gpu-{g}',{'model':'A30'}) for g in range(4)]) for i in range(1,4)]); time.sleep(1)
print('   Pod: "all GPUs of a machine". Machines plain-1 to plain-3 fit.')
apply(claim('whole',[ALL('gpus',M)],[]),pod('whole'))
if not tell('whole'):
    print('   Now I close the sliced machine:'); k('cordon','sliced'); tell('whole')
