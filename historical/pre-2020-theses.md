# Historical GPU research: through 2019

Cutoff: 2019-12-31 (publication, defense, or original technical work). Non-AI GPU computing is the emphasis, not a claim that AI did not exist before 2020. Sources that are later web migrations of older documents are allowed. The previously collected post-2019 material remains in the main README, outside this historical section.

Evidence levels: PDF-BODY = relevant body sections inspected, including page image; RECORD = original university record or author's university page opened, degree/title/date confirmed where stated; LEAD = catalog or indexed historical document, not full-text verified. No thesis is counted as a doctorate merely because its title contains "thesis."

## Doctoral dissertations

| Year | Author and institution | Title and source | Evidence / subject |
|---|---|---|---|
| 2006 | Ian Buck, Stanford | [Stream Computing on Graphics Hardware](https://graphics.stanford.edu/~ianbuck/thesis.pdf) | PDF-BODY; Brook stream programming and GPU mapping; PDF cover September 2006; [2006 Stanford talk biography](https://web.stanford.edu/class/ee380/Abstracts/061129.html) gives 2004 as completion year, so use the document's date for this bibliography. |
| 2011 | Kayvon Fatahalian, Stanford | [Evolving the Real-Time Graphics Pipeline for Micropolygon Rendering](https://www.graphics.stanford.edu/~kayvonf/) | RECORD, dissertation entry, author archive; rendering efficiency and shading. |
| 2014 | Dong Li, University of Texas at Austin | [Orchestrating Thread Scheduling and Cache Management to Improve Memory System Throughput in Throughput Processors](https://www.cs.utexas.edu/~cart/publications/dissertations/dongli.pdf) | PDF-BODY, sections 4.8 and 5.4; cache contention, warp scheduling, negative results. |
| 2015 | Adwait Jog, Penn State | [Design and Analysis of Scheduling Techniques for Throughput Processors](https://adwaitjog.com/pubs.html) | RECORD, author bibliography and BibTeX; [university ETD](https://etda.libraries.psu.edu/catalog/26480) inaccessible in current retrieval. |
| 2015 | Konstantinos Menychtas, University of Rochester | [Fair, protected OS-level scheduling for fast computational accelerators](https://urresearch.rochester.edu/institutionalPublicationPublicView.action?institutionalItemVersionId=28875) | RECORD, PhD and 139 numbered pages; kernel scheduling for black-box GPUs. |
| 2017 | Rachata Ausavarungnirun, Carnegie Mellon | [Techniques for Shared Resource Management in Systems with Throughput Processors](https://doi.org/10.1184/R1/6723512) | RECORD; MeDiC, SMS, MASK, Mosaic, cache/translation contention. |
| 2017 | Reza Mokhtari, University of Toronto | [Methods for GPU acceleration of Big Data applications](https://www.eecg.utoronto.ca/~stumm/Mokhtari-PhD17.html) | RECORD; software cache, CPU-GPU transfers, GPU hash tables. |
| 2017 | Lifeng Liu, Wright State University | [An Optimization Compiler Framework Based on Polyhedron Model for GPGPU](https://corescholar.libraries.wright.edu/etd_all/1746/) | RECORD; compiler-assisted scheduling, reuse and synchronization. |
| 2018 | S. Dublish, University of Edinburgh | [Managing the memory hierarchy in GPUs](https://era.ed.ac.uk/items/9135ed85-07d4-4672-9a3e-447e3a3504b6) | RECORD; cache hierarchy, ring-based data reuse, and Poise (which uses machine learning; not purely non-AI). Original and corrected thesis files listed. |
| 2019 | Aaron W. Hsu, Indiana University | [A data parallel compiler hosted on the GPU](https://scholarworks.iu.edu/dspace/items/3ab772c9-92c9-4f59-bd95-40aff99e8c7a/full) | RECORD; data-parallel tree transformations, compiler construction. |
| 2019 | Changwan Hong, Ohio State | [Code Optimization on GPUs](https://rave.ohiolink.edu/etdc/view?acc_num=osu1557123832601533) | RECORD, 197 pages; separate approaches to regular and irregular workloads. |
| 2018 | Siddharth Rai, IIT Kanpur | [Memory System Optimizations for CPU-GPU Heterogeneous Chip-multiprocessors](https://www.cse.iitk.ac.in/users/mainakc/theses/siddharth-rai.pdf) | Prior index; PDF not re-opened in this pass. |
| 2018 | Vishwesh Jatala, IIT Kanpur | [Hardware and Software Optimizations for GPU Resource Management](https://www.cse.iitk.ac.in/users/karkare/PhD/vishwesh2018gpu.pdf) | Prior index; PDF not re-opened in this pass. |
| 2016 | Tarun Beri, IIT Delhi | [Unicorn: A Bulk Synchronous Programming Model, Framework, and Runtime for Hybrid CPU-GPU Clusters](https://sorav.compiler.ai/pubs/tarun_thesis.pdf) | Prior index; PDF not re-opened in this pass. |
| 2010 | Zachary Jones, Clemson | [A Framework for Virtual Device Driver Development and Virtual Device-Based Performance Modeling](https://open.clemson.edu/all_dissertations/637/) | LEAD; related device virtualization, not exclusively GPUs. |
| 2017/2018 | Hongwen Dai, NC State | [GPU Memory Architecture Optimization](https://repository.lib.ncsu.edu/server/api/core/bitstreams/27c7d43d-6362-4566-8277-e10778ce50a2/content) | LEAD; indexed dates differ; verify defense date and degree on cover before citing as fully confirmed. |

## University thesis collections: doctoral and master's entries must be separated individually

- [UBC Tor Aamodt graduate research records](https://www.grad.ubc.ca/researcher/14692-aamodt): 2015 Inter-core locality aware memory access scheduling; 2013 Deterministic execution on GPU architectures; 2013 Improving GPU programming models through hardware cache coherence; 2012 On Replay and Hazards in Graphics Processing Units. The individual record links on this page give degree and full text; those individual degrees are not asserted here.
- [Virginia Tech SyNeRGy publications](https://synergy.cs.vt.edu/publications.php): thesis section near lines 1600–1684, including Ahmed Helal (2019), Kaixi Hou (2018), Jing Zhang (2018), Konstantinos Krommydas (2017), Ashwin M. Aji (2015), Lokendra Singh Panwar (2014), Thomas Scogland (2014), Shucai Xiao (2013), Paul Sathre (2013), Kenneth Lee (2012), Gabriel Martinez (2011), Mayank Daga (2011), Ajeet Singh (2009). Degree labels require individual PDF confirmation.
- [IIT Kanpur master's catalog](https://www.cse.iitk.ac.in/users/mainakc/mtechalumni.html): pre-2020 GPU virtualization, swapping, lock-free structures, atomics, simulation, OLAP; existing README has individual titles.
- [IIT Kanpur doctoral catalog](https://www.cse.iitk.ac.in/users/mainakc/students.html).
- [IIT Hyderabad compiler lab alumni](https://compilers.cse.iith.ac.in/alumni.html): GPU compilation and numerical kernels; filter by year and degree.
- [Pittsburgh doctoral dissertation search](https://d-scholarship.pitt.edu/catalog?f%5Bresource_type_sim%5D%5B%5D=Dissertation&locale=en&per_page=50&q=GPU+computing&search_field=keyword): mixed dates; use only pre-2020 entries.
- [KIT 2016 master's thesis — Tobias Fleig, Fair Scheduling of GPU Computation Time in Virtualized Environments](https://os.itec.kit.edu/97_3316.php): primary catalog distinguishes paravirtualized prototype from nested proof of concept; reports 2.17% average scheduling overhead in its tested prototype. Not a PhD.
- [RIT 2018 MS thesis — Yash Nimkar, Cache Memory Access Patterns in the GPU Architecture](https://repository.rit.edu/theses/9830/): Multi2Sim experiments; not PhD.

## Historical technical artifacts (not dissertations)

- [Stanford Brook for GPUs, SIGGRAPH 2004](https://lightfield.stanford.edu/papers/brookgpu/)
- [Stanford Data Parallel Computation on Graphics Hardware, technical report 2003](https://hci.stanford.edu/cstr/abstracts/2003-03.html)
- [Berkeley dense linear algebra GPU report, 2008](https://www2.eecs.berkeley.edu/Pubs/TechRpts/2008/EECS-2008-49.html)
- [Berkeley CUDA hardware tutorials, 2011](https://casper.berkeley.edu/wiki/Tutorials-2011)
- [Linux 4.19 i915 architecture documentation](https://www.kernel.org/doc/html/v4.19/gpu/i915.html)

## Body-level fact checks

1. Buck's PDF page index 49 (printed page 38), section 4.8: scatter and gather have distinct semantics; arbitrary read/write dependencies inside kernels would restrict parallelism. Scatter collisions are addressed by a user-supplied reduction operation. Page index 48, printed page 37, describes variable-output order and programmer capacity responsibility; this is historical Brook behavior, not a claim about all CUDA implementations.
2. Li's PDF index 100 (printed page 84), Figure 4.12: SCLUSTER reports 2.44 vs 3.45 speedup for optimal warp throttling and static priority-based cache allocation respectively. Averages 1.41 vs 1.56. These are results under the thesis's experiment, not performance guarantees.
3. Li's PDF indices 147–162 (printed 131–146), section 5.4: evaluates several cache-management configurations. Replacement-only AgeLRU gives about 4% average throughput gain across 14 cache-sensitive benchmarks; GEMM, 3MM, ATAXI regress in the larger benchmark suite. GESUMMV is a counterexample for dynamic selection when its sampled SM0 is idle. Therefore do not extrapolate the average to every GPU workload.
4. CMU repository record identifies separate mechanisms for intra-application, inter-application and inter-address-space interference. Full experimental data and code are not inspected in this pass.
5. Ohio State record explicitly states why the regular-kernel model is not sufficient for irregular workloads. Its complete 197-page dissertation was not inspected.

Scope: historical research starter index, not an exhaustive worldwide census. Full PDF inspection was limited to the relevant Buck and Li sections; other records are leads or bibliographic verification. Do not treat abstract-reported measurements as reproduced experiments. No PDF was copied into GitHub.
