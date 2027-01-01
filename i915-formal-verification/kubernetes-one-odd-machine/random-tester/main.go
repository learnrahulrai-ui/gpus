// Random tester for Kubernetes' device allocator. An independent judge tries all combinations by brute force.
package main

import (
	"context"
	"errors"
	"flag"
	"fmt"
	"maps"
	"math/rand"
	"os"
	"slices"
	"strings"
	"time"

	v1 "k8s.io/api/core/v1"
	r "k8s.io/api/resource/v1"
	"k8s.io/apimachinery/pkg/api/resource"
	metav1 "k8s.io/apimachinery/pkg/apis/meta/v1"
	"k8s.io/apimachinery/pkg/types"
	draapi "k8s.io/dynamic-resource-allocation/api"
	"k8s.io/dynamic-resource-allocation/cel"
	"k8s.io/dynamic-resource-allocation/structured"
	"k8s.io/utils/ptr"
)

type dev struct {
	drv, pool, name, node string // node "" = reachable from all nodes
	attr                  map[string]int64
	model                 string
	cap                   int64 // 0 = none
	multi                 bool
	uses                  map[string]int64 // counter name -> amount
	taint                 bool
}
type req struct {
	name, drv, model string // model "" = any
	all, admin, tol  bool
	count            int
	cap              int64
	subs             []req
}
type con struct {
	attr     string
	distinct bool
	reqs     []string
}
type claim struct {
	name string
	reqs []req
	cons []con
}
type pick struct {
	req *req // the chosen request or subrequest
	nm  string
	d   *dev
	use int64
}
type world struct {
	devs []*dev
	ctr  map[string]map[string]int64 // pool -> counter -> amount
}

func (d *dev) id() string { return d.drv + "/" + d.pool + "/" + d.name }

// ---- judge: written from the API text only
type state struct {
	excl map[string]bool
	used map[string]int64
	shr  map[string]bool
}

func (s state) clone() state { return state{maps.Clone(s.excl), maps.Clone(s.used), maps.Clone(s.shr)} }

func matches(d *dev, q *req) bool {
	return d.drv == q.drv && (q.model == "" || d.model == q.model) && !(d.taint && !q.tol)
}
func countersOK(w *world, s state) bool {
	left := map[string]int64{}
	for p, cs := range w.ctr {
		for c, v := range cs {
			left[p+"|"+c] = v
		}
	}
	for _, d := range w.devs {
		if s.excl[d.id()] || s.shr[d.id()] {
			for c, v := range d.uses {
				left[d.pool+"|"+c] -= v
			}
		}
	}
	for _, v := range left {
		if v < 0 {
			return false
		}
	}
	return true
}

// take: may this request have this device now?
func take(w *world, s state, q *req, d *dev) (state, int64, bool) {
	if q.admin {
		return s, 0, true
	}
	if q.cap > 0 && d.cap < q.cap {
		return s, 0, false
	}
	n := s.clone()
	if d.multi {
		if s.excl[d.id()] {
			return s, 0, false
		}
		use := q.cap
		if use == 0 {
			use = d.cap
		}
		if s.used[d.id()]+use > d.cap {
			return s, 0, false
		}
		n.used[d.id()] += use
		n.shr[d.id()] = true
		if !countersOK(w, n) {
			return s, 0, false
		}
		return n, use, true
	}
	if s.excl[d.id()] || s.shr[d.id()] {
		return s, 0, false
	}
	n.excl[d.id()] = true
	if !countersOK(w, n) {
		return s, 0, false
	}
	return n, 0, true
}
func conOK(c *claim, ps []pick) bool {
	for _, k := range c.cons {
		seen := []int64{}
		for _, p := range ps {
			if len(k.reqs) > 0 && !slices.Contains(k.reqs, p.nm) && !slices.Contains(k.reqs, strings.Split(p.nm, "/")[0]) {
				continue
			}
			v, ok := p.d.attr[k.attr]
			if !ok {
				return false
			}
			if k.distinct && slices.Contains(seen, v) || !k.distinct && len(seen) > 0 && seen[0] != v {
				return false
			}
			seen = append(seen, v)
		}
	}
	return true
}

// solve: is there any way? claims one after the other, all combinations.
func solve(w *world, node string, s state, cs []claim, ci, qi int, ps []pick, budget *int) ([]string, bool) {
	*budget--
	if *budget < 0 {
		return nil, false
	}
	if ci == len(cs) {
		return nil, true
	}
	c := &cs[ci]
	if qi == len(c.reqs) {
		if !conOK(c, ps) {
			return nil, false
		}
		out, ok := solve(w, node, s, cs, ci+1, 0, nil, budget)
		if !ok {
			return nil, false
		}
		var l []string
		for _, p := range ps {
			l = append(l, c.name+"."+p.nm+"="+p.d.id())
		}
		return append(l, out...), true
	}
	top := &c.reqs[qi]
	opts := []*req{top}
	if len(top.subs) > 0 {
		opts = nil
		for i := range top.subs {
			opts = append(opts, &top.subs[i])
		}
	}
	for _, q := range opts {
		nm := top.name
		if q != top {
			nm = top.name + "/" + q.name
		}
		var cand []*dev
		for _, d := range w.devs {
			if (d.node == "" || d.node == node) && matches0(d, q) {
				cand = append(cand, d)
			}
		}
		if q.all {
			if len(cand) == 0 {
				continue
			}
			n, np, ok := s, slices.Clone(ps), true
			for _, d := range cand {
				if d.taint && !q.tol || busy(np, d) {
					ok = false
					break
				}
				var use int64
				if n, use, ok = take(w, n, q, d); !ok {
					break
				}
				np = append(np, pick{q, nm, d, use})
			}
			if ok {
				if l, ok := solve(w, node, n, cs, ci, qi+1, np, budget); ok {
					return l, true
				}
			}
			continue
		}
		var rec func(from, left int, s state, ps []pick) ([]string, bool)
		rec = func(from, left int, s state, ps []pick) ([]string, bool) {
			if left == 0 {
				return solve(w, node, s, cs, ci, qi+1, ps, budget)
			}
			for i := from; i < len(cand); i++ {
				d := cand[i]
				if d.taint && !q.tol || busy(ps, d) {
					continue
				}
				if n, use, ok := take(w, s, q, d); ok {
					if l, ok := rec(i+1, left-1, n, append(slices.Clone(ps), pick{q, nm, d, use})); ok {
						return l, true
					}
				}
			}
			return nil, false
		}
		if l, ok := rec(0, q.count, s, ps); ok {
			return l, true
		}
	}
	return nil, false
}

// within 1 claim a device that can't be shared is given out only 1 time, also with admin access
func busy(ps []pick, d *dev) bool {
	for _, p := range ps {
		if p.d == d && !d.multi {
			return true
		}
	}
	return false
}
func matches0(d *dev, q *req) bool {
	return d.drv == q.drv && (q.model == "" || d.model == q.model) && !(q.cap > 0 && d.cap < q.cap)
}

// ---- translation to their API
var nameOf = map[string]string{"numa": "x.example/numa", "root": "x.example/root"}

func celFor(q *req) []r.DeviceSelector {
	s := `device.driver == "` + q.drv + `"`
	if q.model != "" {
		s += ` && device.attributes["` + q.drv + `"].model == "` + q.model + `"`
	}
	return []r.DeviceSelector{{CEL: &r.CELDeviceSelector{Expression: s}}}
}
func tols(q *req) []r.DeviceToleration {
	if !q.tol {
		return nil
	}
	return []r.DeviceToleration{{Operator: r.DeviceTolerationOpExists}}
}
func caps(q *req) *r.CapacityRequirements {
	if q.cap == 0 {
		return nil
	}
	return &r.CapacityRequirements{Requests: map[r.QualifiedName]resource.Quantity{"mem": *resource.NewQuantity(q.cap, resource.DecimalSI)}}
}
func mode(q *req) r.DeviceAllocationMode {
	if q.all {
		return r.DeviceAllocationModeAll
	}
	return r.DeviceAllocationModeExactCount
}
func (c *claim) api() *r.ResourceClaim {
	o := &r.ResourceClaim{ObjectMeta: metav1.ObjectMeta{Name: c.name, Namespace: "d", UID: types.UID(c.name)}}
	for i := range c.reqs {
		q := &c.reqs[i]
		dr := r.DeviceRequest{Name: q.name}
		if len(q.subs) == 0 {
			dr.Exactly = &r.ExactDeviceRequest{DeviceClassName: "c", Selectors: celFor(q), AllocationMode: mode(q), Count: int64(q.count), Tolerations: tols(q), Capacity: caps(q)}
			if q.admin {
				dr.Exactly.AdminAccess = ptr.To(true)
			}
		}
		for j := range q.subs {
			s := &q.subs[j]
			dr.FirstAvailable = append(dr.FirstAvailable, r.DeviceSubRequest{Name: s.name, DeviceClassName: "c", Selectors: celFor(s), AllocationMode: mode(s), Count: int64(s.count), Tolerations: tols(s), Capacity: caps(s)})
		}
		o.Spec.Devices.Requests = append(o.Spec.Devices.Requests, dr)
	}
	for _, k := range c.cons {
		n := r.FullyQualifiedName(nameOf[k.attr])
		dc := r.DeviceConstraint{Requests: k.reqs}
		if k.distinct {
			dc.DistinctAttribute = &n
		} else {
			dc.MatchAttribute = &n
		}
		o.Spec.Devices.Constraints = append(o.Spec.Devices.Constraints, dc)
	}
	return o
}
func (w *world) slices() []*draapi.ResourceSlice {
	type key struct{ drv, pool, node string }
	g := map[key][]*dev{}
	var ks []key
	for _, d := range w.devs {
		k := key{d.drv, d.pool, d.node}
		if g[k] == nil {
			ks = append(ks, k)
		}
		g[k] = append(g[k], d)
	}
	var out []*draapi.ResourceSlice
	for i, k := range ks {
		n := int64(1)
		if len(w.ctr[k.pool]) > 0 {
			n = 2
		}
		base := r.ResourceSliceSpec{Driver: k.drv, Pool: r.ResourcePool{Name: k.pool, ResourceSliceCount: n}}
		if k.node == "" {
			base.AllNodes = ptr.To(true)
		} else {
			base.NodeName = ptr.To(k.node)
		}
		s := &r.ResourceSlice{ObjectMeta: metav1.ObjectMeta{Name: fmt.Sprint("s", i)}, Spec: base}
		for _, d := range g[k] {
			a := map[r.QualifiedName]r.DeviceAttribute{"model": {StringValue: ptr.To(d.model)}}
			for x, v := range d.attr {
				a[r.QualifiedName(nameOf[x])] = r.DeviceAttribute{IntValue: ptr.To(v)}
			}
			b := r.Device{Name: d.name, Attributes: a}
			if d.cap > 0 {
				b.Capacity = map[r.QualifiedName]r.DeviceCapacity{"mem": {Value: *resource.NewQuantity(d.cap, resource.DecimalSI)}}
				if d.multi {
					b.AllowMultipleAllocations = ptr.To(true)
					cp := b.Capacity["mem"]
					cp.RequestPolicy = &r.CapacityRequestPolicy{Default: resource.NewQuantity(d.cap, resource.DecimalSI), ValidRange: &r.CapacityRequestPolicyRange{Min: resource.NewQuantity(1, resource.DecimalSI)}}
					b.Capacity["mem"] = cp
				}
			}
			if len(d.uses) > 0 {
				cc := r.DeviceCounterConsumption{CounterSet: "cs", Counters: map[string]r.CounterRequirement{}}
				for c, v := range d.uses {
					cc.Counters[c] = r.CounterRequirement{Value: resource.NewQuantity(v, resource.DecimalSI)}
				}
				b.ConsumesCounters = []r.DeviceCounterConsumption{cc}
			}
			if d.taint {
				b.Taints = []r.DeviceTaint{{Key: "x.example/sick", Effect: r.DeviceTaintEffectNoSchedule}}
			}
			s.Spec.Devices = append(s.Spec.Devices, b)
		}
		all := []*r.ResourceSlice{s}
		if n == 2 {
			cs := &r.ResourceSlice{ObjectMeta: metav1.ObjectMeta{Name: fmt.Sprint("s", i, "c")}, Spec: base}
			m := map[string]r.Counter{}
			for c, v := range w.ctr[k.pool] {
				m[c] = r.Counter{Value: *resource.NewQuantity(v, resource.DecimalSI)}
			}
			cs.Spec.SharedCounters = []r.CounterSet{{Name: "cs", Counters: m}}
			all = append(all, cs)
		}
		for _, x := range all {
			var o draapi.ResourceSlice
			if err := draapi.Convert_v1_ResourceSlice_To_api_ResourceSlice(x, &o, nil); err != nil {
				panic(err)
			}
			out = append(out, &o)
		}
	}
	return out
}

type classes struct{}

func (classes) Get(n string) (*r.DeviceClass, error) {
	return &r.DeviceClass{ObjectMeta: metav1.ObjectMeta{Name: n}}, nil
}

func (classes) List() ([]*r.DeviceClass, error) { return nil, nil }

// ---- random worlds
func mkWorld(g *rand.Rand, f feat) *world {
	w := &world{ctr: map[string]map[string]int64{}}
	for di, drv := range []string{"gpu.example", "nic.example"} {
		for _, node := range []string{"n0", "n1", ""} {
			if node == "" && (!f.shared || g.Intn(3) > 0) {
				continue
			}
			pool := fmt.Sprint("p", di, node)
			n := 1 + g.Intn(4)
			ctr := f.counters && di == 0 && g.Intn(2) == 0
			if ctr {
				w.ctr[pool] = map[string]int64{"m": int64(2 + g.Intn(3))}
			}
			for i := 0; i < n; i++ {
				d := &dev{drv: drv, pool: pool, name: fmt.Sprint("d", i), node: node, model: string(rune('a' + g.Intn(2))), attr: map[string]int64{}}
				if g.Intn(8) > 0 {
					d.attr["numa"] = int64(g.Intn(2))
				}
				if g.Intn(8) > 0 {
					d.attr["root"] = int64(g.Intn(3))
				}
				if f.capacity && g.Intn(2) == 0 {
					d.cap = int64(1 + g.Intn(4))
					d.multi = g.Intn(3) > 0
				}
				if ctr && g.Intn(4) > 0 {
					d.uses = map[string]int64{"m": int64(1 + g.Intn(3))}
				}
				if f.taints && g.Intn(6) == 0 {
					d.taint = true
				}
				w.devs = append(w.devs, d)
			}
		}
	}
	return w
}
func mkReq(g *rand.Rand, f feat, name string, sub bool) req {
	q := req{name: name, drv: []string{"gpu.example", "nic.example"}[g.Intn(2)], count: 1 + g.Intn(2)*g.Intn(2)}
	if g.Intn(3) == 0 {
		q.model = string(rune('a' + g.Intn(2)))
	}
	if f.all && g.Intn(4) == 0 {
		q.all, q.count = true, 0
	}
	if f.admin && !sub && g.Intn(8) == 0 {
		q.admin = true
	}
	if f.taints && g.Intn(3) == 0 {
		q.tol = true
	}
	if f.capacity && g.Intn(4) == 0 {
		q.cap = int64(1 + g.Intn(3))
	}
	return q
}
func mkClaims(g *rand.Rand, f feat, k int) []claim {
	var cs []claim
	for i := 0; i < 1+g.Intn(2); i++ {
		c := claim{name: fmt.Sprintf("c%d-%d", k, i)}
		for j := 0; j < 1+g.Intn(3); j++ {
			n := fmt.Sprint("r", j)
			if f.subs && g.Intn(4) == 0 {
				q := req{name: n}
				for l := 0; l < 2; l++ {
					q.subs = append(q.subs, mkReq(g, f, fmt.Sprint("s", l), true))
				}
				c.reqs = append(c.reqs, q)
			} else {
				c.reqs = append(c.reqs, mkReq(g, f, n, false))
			}
		}
		for j := 0; j < g.Intn(3); j++ {
			k := con{attr: []string{"numa", "root"}[g.Intn(2)], distinct: f.distinct && g.Intn(3) == 0}
			if g.Intn(2) == 0 && len(c.reqs) > 1 {
				for _, q := range c.reqs {
					if g.Intn(3) > 0 {
						k.reqs = append(k.reqs, q.name)
					}
				}
			}
			c.cons = append(c.cons, k)
		}
		cs = append(cs, c)
	}
	return cs
}

type feat struct{ all, subs, admin, taints, capacity, counters, distinct, shared bool }

func main() {
	seed := flag.Int64("seed", 1, "")
	secs := flag.Int("secs", 20, "")
	which := flag.String("with", "all,subs,admin,taints,capacity,counters,distinct,shared", "")
	impl := flag.String("impl", "", "stable, incubating or experimental")
	show := flag.Int("show", 3, "examples per kind")
	skip := flag.String("skip", "", "kinds not to show")
	flag.Parse()
	h := func(s string) bool { return slices.Contains(strings.Split(*which, ","), s) }
	f := feat{h("all"), h("subs"), h("admin"), h("taints"), h("capacity"), h("counters"), h("distinct"), h("shared")}
	fs := structured.Features{AdminAccess: true, PrioritizedList: true, PartitionableDevices: true, DeviceTaints: true, ConsumableCapacity: true}
	if *impl != "" {
		structured.EnableAllocators(*impl)
	}
	kinds := map[string]int{}
	end := time.Now().Add(time.Duration(*secs) * time.Second)
	runs, oks, nos := 0, 0, 0
	report := func(k string, sd int64, w *world, node string, cs []claim, committed []string, msg string) {
		kinds[k]++
		if kinds[k] > *show || slices.Contains(strings.Split(*skip, ","), k) {
			return
		}
		fmt.Printf("==== %s (seed %d, node %s)\n%s\n", k, sd, node, msg)
		for _, d := range w.devs {
			if d.node == "" || d.node == node {
				fmt.Printf("  device %s model=%s %v cap=%d multi=%v uses=%v taint=%v\n", d.id(), d.model, d.attr, d.cap, d.multi, d.uses, d.taint)
			}
		}
		fmt.Printf("  counters %v, in use before: %v\n", w.ctr, committed)
		for _, c := range cs {
			fmt.Printf("  claim %s constraints=%+v\n", c.name, c.cons)
			for _, q := range c.reqs {
				fmt.Printf("    %+v\n", q)
			}
		}
	}
	for sd := *seed; time.Now().Before(end); sd++ {
		g := rand.New(rand.NewSource(sd))
		w := mkWorld(g, f)
		sl := w.slices()
		s := state{map[string]bool{}, map[string]int64{}, map[string]bool{}}
		var hist []*r.AllocationResult
		var committed []string
		byID := map[string]*dev{}
		for _, d := range w.devs {
			byID[d.id()] = d
		}
		for k := 0; k < 4; k++ {
			cs := mkClaims(g, f, k)
			var ac []*r.ResourceClaim
			for i := range cs {
				ac = append(ac, cs[i].api())
			}
			node := []string{"n0", "n1"}[g.Intn(2)]
			var as structured.AllocatedState
			structured.AddToAllocatedState(&as, slices.Values(hist), fs)
			a, err := structured.NewAllocator(context.Background(), fs, as, classes{}, sl, cel.NewCache(50, cel.Features{}))
			if err != nil {
				fmt.Println("new:", err)
				os.Exit(1)
			}
			runs++
			res, err := a.Allocate(context.Background(), &v1.Node{ObjectMeta: metav1.ObjectMeta{Name: node}}, ac)
			budget := 300000
			if res == nil {
				nos++
				l, ok := solve(w, node, s, cs, 0, 0, nil, &budget)
				if ok {
					kind := "MISSED: says no, but a way exists"
					if err != nil {
						kind = "MISSED, with fatal error"
						if errors.Is(err, structured.ErrFailedAllocationOnNode) {
							kind = "MISSED, with error for this node"
						}
					}
					report(kind, sd, w, node, cs, committed, fmt.Sprintf("  allocator: %v\n  judge: %v", err, l))
				} else if err != nil && !errors.Is(err, structured.ErrFailedAllocationOnNode) {
					report("FATAL error where 'no' is the answer", sd, w, node, cs, committed, fmt.Sprintf("  allocator: %v", err))
				}
				continue
			}
			oks++
			// check the answer
			bad, n := "", s
			for ci := range cs {
				c := &cs[ci]
				var ps []pick
				cnt := map[string]int{}
				for _, x := range res[ci].Devices.Results {
					d := byID[x.Driver+"/"+x.Pool+"/"+x.Device]
					parts := strings.Split(x.Request, "/")
					var q *req
					for i := range c.reqs {
						if c.reqs[i].name == parts[0] {
							q = &c.reqs[i]
							if len(parts) == 2 {
								for j := range q.subs {
									if q.subs[j].name == parts[1] {
										q = &q.subs[j]
										break
									}
								}
							}
						}
					}
					if !matches(d, q) {
						bad = "device does not match request " + x.Request
					}
					if busy(ps, d) {
						bad = "same device 2 times in a claim: " + d.id()
					}
					var ok bool
					var use int64
					if n, use, ok = take(w, n, q, d); !ok {
						bad = "device is not free or too much is taken: " + d.id()
					}
					ps = append(ps, pick{q, x.Request, d, use})
					cnt[x.Request]++
				}
				if !conOK(c, ps) {
					bad = "constraint broken"
				}
				for i := range c.reqs {
					q := &c.reqs[i]
					got, want, nm := 0, 0, q.name
					for m, v := range cnt {
						if strings.Split(m, "/")[0] == q.name {
							got, nm = v, m
						}
					}
					if p := strings.Split(nm, "/"); len(p) == 2 {
						for j := range q.subs {
							if q.subs[j].name == p[1] {
								q = &q.subs[j]
								break
							}
						}
					}
					want = q.count
					if q.all {
						want = 0
						for _, d := range w.devs {
							if (d.node == "" || d.node == node) && matches0(d, q) {
								want++
							}
						}
					}
					if got != want {
						bad = fmt.Sprintf("request %s got %d devices instead of %d", nm, got, want)
					}
				}
			}
			if bad != "" {
				report("WRONG ANSWER: "+strings.Split(bad, ":")[0], sd, w, node, cs, committed, "  "+bad)
				break
			}
			s = n
			for i := range res {
				hist = append(hist, &res[i])
				for _, x := range res[i].Devices.Results {
					committed = append(committed, x.Request+"="+x.Driver+"/"+x.Pool+"/"+x.Device)
				}
			}
		}
	}
	fmt.Printf("%d questions: %d yes, %d no. Findings: %v\n", runs, oks, nos, kinds)
}
