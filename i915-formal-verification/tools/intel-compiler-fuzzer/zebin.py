"""reads Intel's kernel binary (ELF with a text description of each kernel)"""
import re, struct
def sections(b):
    shoff = struct.unpack_from('<Q', b, 0x28)[0]; n, si = struct.unpack_from('<HH', b, 0x3c); S = [struct.unpack_from('<IIQQQQIIQQ', b, shoff + 64 * i) for i in range(n)]
    st = b[S[si][4]:S[si][4] + S[si][5]]; return {st[s[0]:st.index(b'\0', s[0])].decode(): b[s[4]:s[4] + s[5]] for s in S}
def kernels(b):
    s = sections(b); z = s['.ze_info'].decode().rstrip('\0'); z = z.split('\nkernels_misc_info')[0]; r = {}
    for part in re.split(r'\n  - name: +', z)[1:]:
        name = part.split('\n')[0].strip(); k = dict(name=name, code=s['.text.' + name], rel=s.get('.rel.text.' + name), args=[], pt=[], mem=[], simd=32, inline=0, grf=128, slm=0, barrier=0, skip=0)
        for f, g in (('simd_size', 'simd'), ('inline_data_payload_size', 'inline'), ('grf_count', 'grf'), ('slm_size', 'slm'), ('barrier_count', 'barrier'), ('offset_to_skip_per_thread_data_load', 'skip')):
            m = re.search(r'\n      %s: +(\d+)' % f, part)
            if m: k[g] = int(m.group(1))
        for sec, key in (('payload_arguments', 'args'), ('per_thread_payload_arguments', 'pt'), ('per_thread_memory_buffers', 'mem')):
            m = re.search(r'\n    %s:\s*\n((?:      .*\n?)+)' % sec, part + '\n')
            if m:
                for it in re.split(r'(?:^|\n)      - ', m.group(1))[1:]: k[key].append({a: v.strip() for a, v in re.findall(r'(?:^|\n) *([a-z_0-9]+): +([^\n]*)', it)})
        r[name] = k
    return r
if __name__ == '__main__':
    import sys, collections
    K = kernels(open(sys.argv[1], 'rb').read()); print(len(K)); c = collections.Counter()
    for k in K.values(): c[(k['simd'], k['grf'], k['inline'], tuple((a['arg_type'], a.get('addrmode'), a['offset'], a['size']) for a in k['args']), tuple((a['arg_type'], a['size']) for a in k['pt']), tuple(sorted(tuple(a.items()) for a in k['mem'])), k['rel'] is not None and len(k['rel']))] += 1
    for a, n in c.most_common(14): print(n, a)
