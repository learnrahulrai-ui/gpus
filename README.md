# IIT GPU Programming Courses

A link index of IIT university courses and open courses on CUDA, GPU architecture, parallel programming, high-performance computing, and GPU systems.

Collected: 2026-12-05. This index preserves every link from the original research list (19 course entries, including alternate offerings). It is not a guaranteed exhaustive inventory of all 23 IITs. Student repositories are distinguished from instructor material and external tools. "Not verified" means a public course-specific repository was not established.

## Course links

| Institute / Course | Course pages, lectures, labs, exams | GitHub / code |
| --- | --- | --- |
| IIT Madras — CS6023 GPU Programming | [July 2026](https://cse.iitm.ac.in/~rupesh/teaching/gpu/jul26/), [January 2025](https://www.cse.iitm.ac.in/~rupesh/teaching/gpu/jan25/) | [2025 student assignments](https://github.com/ppmurmu/CS6023-GPU-programming), [2022 student assignments](https://github.com/arjunmenonv/GPU-Programming) |
| IIT Bombay — CS794 Systems for Machine Learning | [Lectures and assignments](https://www.cse.iitb.ac.in/~mythili/sysml/) | [Instructor-linked SysMLBook](https://github.com/mythilivutukuru/SysMLBook) |
| IIT Kharagpur — CS61064 High Performance Parallel Programming | [2026 lectures, labs, assignments and exams](https://cse.iitkgp.ac.in/~soumya/hp3/hp3.html) | [Student parallel programming assignments](https://github.com/swag2198/Parallel-Programming) |
| IIT Delhi — COL380 Introduction to Parallel and Distributed Programming | [2024](https://www.cse.iitd.ac.in/~rijurekha/col380_2024.html), [2025](https://www.cse.iitd.ac.in/~subodh/courses/COL380/) | [Student CUDA PCA assignment](https://github.com/SandboxHead/CUDA_PCA_jacobi) |
| IIT Kanpur — CS623 GPU Architecture and Programming | [Autumn 2026 lectures, assignments and exam](https://www.cse.iitk.ac.in/users/cs623/2026Autumn/lectures623.html) | [NVBit](https://github.com/NVlabs/NVBit) (external NVIDIA instrumentation framework, not course repository) |
| IIT Kanpur — CS610 Programming for Performance | [2026 course](https://www.cse.iitk.ac.in/users/swarnendu/courses/autumn2026-cs610/) | [Student assignments](https://github.com/apragati22/CS610-Programming-for-performance) |
| IIT Kanpur — CS433 Parallel Programming | [Official syllabus](https://cse.iitk.ac.in/pages/CS433.html) | Not verified |
| IIT Delhi — COL730 Parallel Programming | [2024](https://cse.iitd.ac.in/~subodh/courses/COL730/), [2022](https://www.cse.iitd.ac.in/~rijurekha/col730_2022.html) | [Student matrix-vector multiplication assignment](https://github.com/agarwal-ayushi/Parallel-Matrix-Vector-Multiplication) |
| IIT Hyderabad — CS5013 GPU Programming | [Faculty course listings](https://compilers.cse.iith.ac.in/courses.html) | Not verified |
| IIT Palakkad — CS5658 GPU Programming | [Official syllabus](https://cse.iitpkd.ac.in/courses/cs5658-GPU-Programming/) | Not verified |
| IIT Guwahati — CS528 High Performance Computing | [Syllabus with CUDA assignments](https://www.iitg.ac.in/cse/public_html_31012025/course-list.php?id=CS528) | Not verified |
| IIT Guwahati — EE694 Introduction to Parallel Computing | [Official syllabus](https://www.iitg.ac.in/eee/electsyl.html) | Not verified |
| IIT Jodhpur — GPU Programming | [Elective syllabus listing](https://iitj.ac.in/PageImages/Gallery/03-2025/hSpecialization_CSE.html) | [Instructor website repository, including exam material](https://github.com/binodkumar23/binodkumar23.github.io) |
| IIT Bombay — DS203 Programming for Data Science | [Course materials](https://www.ieor.iitb.ac.in/files/faculty/mhanawal/Courses/DS203_Aug2021/DS203_Aug2021.html) | Not verified |
| IIT Kharagpur — GPU Architectures and Programming | [NPTEL 2026](https://onlinecourses.nptel.ac.in/e-learning/preview/noc26_cs43) | Not verified |
| IIT Madras — GPU Programming with CUDA | [February 2022 open course](https://www.cse.iitm.ac.in/~rupesh/teaching/gpu/feb22/) | Code on course website |
| IIT Kanpur — Practical High-Performance Computing | [NPTEL 2026](https://www.nptel.ac.in/courses/106104577) | Not verified |
| IIT Goa — CUDA Shiksha | [30-hour CUDA course](https://iitgoa.ac.in/cudashiksha/index.php) | Not verified |
| IIT Madras — High-Performance Parallel Computing | [Course syllabus](https://hpce.iitm.ac.in/website/hpce-web/pages/About%20course.html) | Not verified |

## Additional IIT Madras resources

- [CS6023 student repository — sgauthamr2001](https://github.com/sgauthamr2001/CS6023-GPU-Programming)
- [Rupesh Nasre's teaching archive, including historical GPU course offerings](https://cse.iitm.ac.in/~rupesh/?mode=Teaching)

## Suggested study order for low-level GPU engineering

| Priority | Course | Topics to investigate |
| --- | --- | --- |
| 1 | IIT Kanpur CS623 | GPU drivers, PCIe, DMA, IOMMU, address translation, instrumentation, CUDA |
| 2 | IIT Madras CS6023 | Atomics, memory consistency, persistent kernels, PTX, warp operations, multi-GPU |
| 3 | IIT Bombay CS794 | Matrix multiplication, FlashAttention, distributed training, inference |
| 4 | IIT Kharagpur CS61064 | CUDA kernel optimization, convolution, tiling, transformer operations |
| 5 | IIT Kanpur CS610 | Hardware-aware optimization, profiling, vectorization, CUDA |

The study order is a recommendation, not an official university ranking. The links are retained from the prior research; individual endpoints were not independently rechecked during this commit. No third-party course files or student solutions have been copied into this repository.

## PhD dissertations on GPUs

| IIT | Dissertation | Researcher / year | Source |
| --- | --- | --- | --- |
| Kanpur | Memory System Optimizations for CPU-GPU Heterogeneous Chip-multiprocessors | Siddharth Rai, 2018 | [Full PDF](https://www.cse.iitk.ac.in/users/mainakc/theses/siddharth-rai.pdf), [PhD archive](https://www.cse.iitk.ac.in/users/mainakc/students.html) |
| Kanpur | Hardware and Software Optimizations for GPU Resource Management | Vishwesh Jatala, 2018 | [Full PDF](https://www.cse.iitk.ac.in/users/karkare/PhD/vishwesh2018gpu.pdf) |
| Delhi | System Software in Edge GPU Platforms for Urban Sustainability Applications in Developing Countries | Omais Shafi, 2025 | [Repository PDF](https://ir.iitd.ac.in/server/api/core/bitstreams/c2bc2c90-019e-41a4-9dcb-c61b8e413356/content) |
| Delhi | Unicorn: A Bulk Synchronous Programming Model, Framework, and Runtime for Hybrid CPU-GPU Clusters | Tarun Beri, 2016 | [Full PDF](https://sorav.compiler.ai/pubs/tarun_thesis.pdf), [Supervisor archive](https://sorav.compiler.ai/) |
| Guwahati | Development of GPU-based Strategies for Finite Element Simulation of Elastoplastic Problems | 2024 | [PDF](https://gyan.iitg.ac.in/server/api/core/bitstreams/e5777994-f8e3-4372-a75a-e6e31296677b/content) |
| Guwahati | GPU Acceleration of Finite Element Analysis and Its Application to Large-Scale Structural Topology Optimization | 2022 | [Thesis and synopsis archive](https://iitg.ac.in/dsharma/stud.html) |
| Guwahati | GPU-based Strategies for Accelerating Topology Optimization of 3D Continuum Structures using Unstructured Mesh | 2023 | [Thesis and synopsis archive](https://iitg.ac.in/dsharma/stud.html) |

## IIT Kanpur MS/M.Tech thesis collection

Source: [Mainak Chaudhuri's M.Tech alumni catalog](https://www.cse.iitk.ac.in/users/mainakc/mtechalumni.html). Individual full-text PDFs are not confirmed for all titles.

| Year | Thesis | Researcher |
| --- | --- | --- |
| 2020 | An Improved GPU-friendly Skip-list | Varun Jindal |
| 2017 | On Scheduling of Fully Virtualized GPUs in Integrated Graphics Hardware | Abhishek Rose |
| 2017 | Exploring Page Swapping Mechanism for Integrated GPUs in CPU-GPU Heterogeneous Processors | Swapnil Mhamane |
| 2017 | Accelerating Migratory Compression with GPUs | Tarun Kumar Bhargava |
| 2015 | GPU-accelerated Concurrency Testing | Atul Ramanath Pai |
| 2014 | Executing OLAP Queries on GPU | Manish Kumar |
| 2014 | Harnessing GPU Computing Power from Haskell: Database Implementation | Pankaj Aher |
| 2014 | Speculative Loop Parallelization on Graphics Processors | Priyanka Laddha |
| 2014 | Accelerating GPU Atomics with Selective Local Caching of Atomic Data | Snehal S. Motarwar |
| 2014 | Parallel Simulation of Cache Hierarchy on CPU-GPU Heterogeneous Platforms | Kavish Aggarwal |
| 2014 | An Empirical Study of Parallel Max-flow Computation on CPU-GPU Heterogeneous Platforms | Dhaval R. Joshi |
| 2013 | Atomic-Free Multi-GPU Computation of Minimum Spanning Tree and All-pair Shortest Path | Hemant Patre |
| 2013 | Using Graphics Processors for Instruction Set Simulation | Parveen Kumar |
| 2013 | K-means Clustering Algorithm: Efficient Implementation on Graphics Processing Units | Kunjan Aggarwal |
| 2012 | Performance Evaluation of Concurrent Lock-free Data Structures on Graphics Processing Units | Prabhakar Misra |
| 2012 | Parallel Clustering Algorithms for Graphics Processing Units | Arpan Maheshwari |
| 2010 | Caching Alternatives for Discrete and Integrated Graphics | Rachit Agrawal |
| 2010 | Memory Controller Scheduling Policies for Discrete and Integrated Graphics | Rahul Patil |
| 2010 | CUDA-LF: A Lock-Free Data Structure Library for GPGPU | Priyank Faldu |

## Additional master's theses

| IIT | Thesis | Researcher / year | Source |
| --- | --- | --- | --- |
| Hyderabad | Polyhedral Compilation: Applications, Approximations and GPU-specific Optimizations | Abhishek A. Patwardhan, M.Tech (Research Assistantship), 2018 | [Compiler research alumni archive](https://compilers.cse.iith.ac.in/alumni.html) |
| Kanpur | CRINK: Improved Automatic CUDA Code Generation for Affine C Programs | Kamna, M.Tech, 2015 | [PDF](https://www.cse.iitk.ac.in/users/karkare/MTP/2014-15/kamna2015crink.pdf) |
| Bombay | Scientific Computation on Graphics Processing Unit Using CUDA | Pradip Panchal, M.Tech, 2011 | [PDF](https://www.ee.iitb.ac.in/~hpc/pradip.pdf) |
| Hyderabad | Optimization and Parallelization of Tensor and ODE/PDE Computations on GPU | M.Tech | [PDF](https://raiithold.iith.ac.in/4112/1/Thesis_Mtech_CS_4112.pdf) |
| Hyderabad | GPU-Based Multi-Level Parallelization for Hines Solver and Some Related Problems | MS | [Thesis catalog](https://compilers.cse.iith.ac.in/alumni.html) |

## Postgraduate GPU courses

Some entries overlap with the original course index; additional syllabus URLs are retained.

| IIT | Course | Official material |
| --- | --- | --- |
| Tirupati | CS512L GPU Computing | [Syllabus](https://files.iittp.ac.in/pdfs/syllabus/2022_NewCourses/CSE/CS512L.pdf) |
| Bhubaneswar | CS6L075 GPU Programming and Architecture | [M.Tech curriculum](https://www.iitbbs.ac.in/wp-content/uploads/2025/08/MTech_CSE_Curriculum_2025.pdf) |
| Mandi | CS508 Introduction to Heterogeneous Computing | [PG syllabus, page 306](https://iitmandi.ac.in/files/iit%20mandi%20courses29_07_2024.pdf#page=306) |
| Dhanbad | NMCD510 GPU Computing | [Course catalog](https://people.iitism.ac.in/~academics/Academic/mc) |
| Palakkad | CS5005 Parallel Programming | [Syllabus](https://cse.iitpkd.ac.in/courses/cs5005-Parallel-Programming/) |
| Palakkad | CS5658 GPU Programming | [Syllabus](https://cse.iitpkd.ac.in/courses/cs5658-GPU-Programming/) |
| Hyderabad | CS5013 GPU Programming | [Course catalog](https://compilers.cse.iith.ac.in/courses.html) |
| Kanpur | CS623 GPU Architecture and Programming | [Course material](https://www.cse.iitk.ac.in/users/cs623/2026Autumn/lectures623.html), [Official syllabus](https://www.cse.iitk.ac.in/pages/CS623.html) |
| Madras | CS6023 GPU Programming | [Course material](https://cse.iitm.ac.in/~rupesh/teaching/gpu/jul26/) |
| Jodhpur | GPU Programming | [PG curriculum](https://iitj.ac.in/PageImages/Gallery/07-2025/Curriculum-MTechMTech-PhDPhD-CSEAY2021Onwards.pdf) |
| Roorkee | High Performance Computing | [Course syllabus](https://iitr.ac.in/Departments/Computer%20Science%20and%20Engineering%20Department/static/Academics/Programmes/CS_PDF.pdf#page=64) |
| Bhubaneswar | Multiprocessor Architectures and Programming | [CUDA, gem5 and GPGPU-Sim](https://secs.iitbbs.ac.in/index.php/gian-course-on-multiprocessor-architectures-and-programming/) |
| Dharwad | High Performance Computing | [Curriculum](https://www.iitdh.ac.in/sites/default/files/2025-12/Computer%20Science%20Engineering.pdf#page=66) |
| Kharagpur | GPU Architectures and Programming | [NPTEL 2025](https://onlinecourses.nptel.ac.in/e-learning/preview/noc25_cs37) |

## IIT GPU research groups and institutional thesis archives

| IIT | Research group / archive | Resources |
| --- | --- | --- |
| Kanpur | Mainak Chaudhuri | [PhD theses](https://www.cse.iitk.ac.in/users/mainakc/students.html), [M.Tech theses](https://www.cse.iitk.ac.in/users/mainakc/mtechalumni.html) |
| Madras | PACE Laboratory | [Alumni theses](https://pace.cse.iitm.ac.in/alumni.php), [Publications](https://pace.cse.iitm.ac.in/pubs.php) |
| Madras | Rupesh Nasre | [GPU research and software artifacts](https://www.cse.iitm.ac.in/~rupesh/?mode=Research) |
| Hyderabad | Compilers Laboratory | [Theses](https://compilers.cse.iith.ac.in/alumni.html), [Institutional repository](https://raiith.krc.iith.ac.in/) |
| Kharagpur | Soumyajit Dey | [GPU scheduling and runtime research](https://cse.iitkgp.ac.in/~soumya/students.html) |
| Kharagpur | Aritra Hazra | [Research projects, GPU SAT solvers](https://cse.iitkgp.ac.in/~aritrah/service.html) |
| Delhi | Sorav Bansal | [Compiler and heterogeneous computing dissertations](https://sorav.compiler.ai/) |
| Delhi | Central Library | [Doctoral thesis repository](https://library.iitd.ac.in/page/phd-theses/) |
| Guwahati | Deepak Sharma | [GPU scientific computing dissertations](https://iitg.ac.in/dsharma/stud.html) |
| Bhubaneswar | Computer Architecture Research | [GPU pipeline verification, cache, scheduling, CXL](https://secs.iitbbs.ac.in/index.php/broad-research-areas-ph-d-and-ms-r-admission/) |
| Roorkee | Central Library | [Electronic theses and dissertations](https://mgcl.iitr.ac.in/ethesis_edissertations.php) |

## External GPU research tools

These are external projects, not IIT-owned course repositories.

| Repository | Purpose |
| --- | --- |
| [NVIDIA NVBit](https://github.com/NVlabs/NVBit) | GPU binary instrumentation |
| [GPGPU-Sim](https://github.com/gpgpu-sim/gpgpu-sim_distribution) | GPU architecture simulation |
| [Accel-Sim](https://github.com/accel-sim/accel-sim-framework) | GPU performance simulation |
| [gem5](https://github.com/gem5/gem5) | CPU-GPU architecture and memory simulation |

For GPU kernel-driver research, start with fully virtualized GPU scheduling, integrated GPU page swapping, CPU-GPU memory systems, and GPU resource management. These studies address the interactions among memory ownership, execution progress, and resource isolation.

Scope and verification: 7 PhD dissertations, 24 master's thesis entries, 14 postgraduate course entries, 11 research group/archive entries and 4 external research tools have been carried over from the follow-up research. The polyhedral compilation thesis is classified as M.Tech, not PhD. This is not an exhaustive list of all 23 IITs. Some entries have only catalogs or abstracts and some PDF endpoints were not visually verified in the research. Links are preserved rather than revalidated in this commit; no third-party PDFs or source archives were uploaded.
