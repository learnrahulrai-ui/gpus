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

## Worldwide GPU courses beyond the usual headline universities

Collected 2026-12-05. The selection emphasizes regional public universities, specialist technical universities, university of applied sciences programs, and less frequently cited research institutions. No formal prestige ranking is implied. Official course sites and instructor-authored repositories are distinguished from student coursework and training workshops. Public availability of a landing page does not guarantee access to every assignment or grading system.

### Europe

| Institution | Course / resource | Links and availability |
| --- | --- | --- |
| University of Luxembourg | GPU Programming | [Course exercise repository](https://github.com/ptal/gpu-programming-uni.lu) — CUDA exercise files |
| Saarland University | GPU Programming, 2020 | [Course and assignment information](https://graphics.cg.uni-saarland.de/courses/gpu-2020/index.html) — reduction, scan, sorting, performance competition |
| Brno University of Technology | Parallel Computations on GPU (PCG) | [Official syllabus](https://www.fit.vut.cz/study/course/PCG/) — CUDA, dynamic parallelism, NVLink, MPI, OpenACC, practical labs |
| Czech Technical University in Prague | General-Purpose Computing on GPU | [Official course](https://bilakniha.cvut.cz/en/predmet1576606.html) — CUDA/OpenCL, parallel primitives |
| Czech Technical University in Prague | GPU Architectures and Programming | [Course syllabus](https://bilakniha.cvut.cz/en/predmet6072006.html), [English master's catalog entry](https://bilakniha.cvut.cz/en/predmet6628706.html) |
| University of Catania | GPGPU | [Instructor course site](https://www.dmi.unict.it/bilotta/gpgpu/index.en.html) — CUDA/ROCm, debugging and profiling |
| University of Genoa | High Performance Computing | [Student assignments](https://github.com/sinahatami/hpc) — CUDA, OpenMP, MPI |
| University of Thessaly | High Performance Computing | [Student coursework](https://github.com/sliaskonis/High-Performance-Computing) |
| OTH (German university of applied sciences) | GPU Computing | [Student practical exercises](https://github.com/Mushroomator/GPU-Computing) — taught by Wai-Kong Lee of Gachon University |
| Heidelberg University | GPU Computing, winter 2025 | [Student exercises and project](https://github.com/cmxin24/GPU-Computing-25WS) |
| Friedrich-Alexander-Universität Erlangen-Nürnberg (FAU) | NHR@FAU GPU training | [Training GitHub organization](https://github.com/nhr-fau-training) — CUDA C/C++, GPU performance analysis |
| Riga Technical University | Massively Parallel GPU Computing with CUDA | [Official training](https://hpc.rtu.lv/training-courses/gpu-computing-with-cuda/?lang=en) — hands-on exercises |
| Armenian Slavonic University | CUDA course, lectures and labs | [Course repository](https://github.com/gagikh/cuda) |
| University of Copenhagen (DIKU) | Programming Massively Parallel Hardware | [2024 course repository](https://github.com/diku-dk/pmph-e2024-pub), [2026 course repository](https://github.com/diku-dk/pmph-e2026-pub) — CUDA, Futhark, OpenMP, labs and assignments |
| University of Copenhagen (DIKU) | Data Parallel Programming | [2022 course repository](https://github.com/diku-dk/dpp-e2022-pub) — Futhark, parallel scans, GPU compilation |
| Uppsala University | Accelerator-Based Programming, 1TD054 | [Official 2026 course](https://www.uu.se/en/study/course?query=1TD054) |
| KTH Royal Institute of Technology | HPC doctoral course FDD3258 | [Official syllabus](https://www.kth.se/student/kurser/kurs/FDD3258?l=en) |
| KTH Royal Institute of Technology | Applied GPU Programming | [Student assignments](https://github.com/olapiv/kth-applied-gpu-programming) |
| TU Delft | Programming on the GPU with CUDA | [Official short course](https://www.tudelft.nl/en/tu-delft-institute-for-computational-science-and-engineering/education/courses/cuda-programming) |
| UPC / Barcelona Supercomputing Center | PUMPS+AI summer school | [Official 2026 program](https://pumps.bsc.es/) — graduate/research training on massively parallel systems |
| Óbuda University | GPU Programming doctoral course | [Doctoral course catalog, page 10](https://aiamdi.uni-obuda.hu/wp-content/uploads/2023/09/OE_AIAMDI_PhD-courses_2023_July.pdf#page=10) — indexed syllabus, PDF not visually checked |
| Aalto University / Aarhus University / KTH / Nordic partners | GPU Programming | [Introductory materials](https://enccs.github.io/intro-gpu-programming/), [Extended training](https://enccs.github.io/gpu-programming/) — collaborative training, not separate degree courses |
| University of Helsinki / CSC | Introduction to GPU Programming | [Course and exercises](https://csc.fi/en/training-calendar/introduction-to-gpu-programming/), [CUDA exercise repository](https://github.com/csc-training/CUDA) — training and university registration |
| Eindhoven University of Technology / CERN | GPU programming | [2026 course repository](https://github.com/CERN-STEAM-Academy/26-GPU-PROGRAMMING) — collaborative workshop |

### North America

| Institution | Course / resource | Links and availability |
| --- | --- | --- |
| Colorado State University | CS475 Parallel Programming | [2015 assignments](https://www.cs.colostate.edu/~cs475/f15/home_assignments.php), [2016 assignments](https://www.cs.colostate.edu/~cs475/f16/home_assignments.php) — CUDA lab and programming assignment |
| Calvin University | CS374 High Performance Computing | [Course syllabus and CUDA lab](https://cs.calvin.edu/courses/cs/374/syllabus/) |
| Gordon College | CPS343 | [Assignments and CUDA exercise](https://www.math-cs.gordon.edu/courses/cps343/assignments.html) |
| University of Rochester | CSC258 | [GPU/CUDA programming assignment](https://www.cs.rochester.edu/users/faculty/sandhya/csc258/assignments/proj_gpus_cuda.html) — CPU/GPU performance comparison |
| Northeastern University | GPU Class Materials | [Instructor training archive](https://ece.northeastern.edu/groups/nucar/Analogic/) — introductory and intermediate CUDA |
| Texas A&M University | GPU programming training | [CUDA basics](https://hprc.tamu.edu/training/intro_cuda.html), [Intermediate CUDA](https://hprc.tamu.edu/training/intermediate_cuda.html), [CUDA Tile C++](https://hprc.tamu.edu/training/aces_cudaTile.html) |
| University of Texas at San Antonio | HPC training | [Training page](https://www.utsa.edu/techsolutions/ResearchSupport/training.html) — CUDA workshop |
| University of Houston | HPE DSI 303 | [GPU Programming course](https://hpedsi.uh.edu/education/courses/hpe-dsi-303) |
| UC Davis | GPU computing | [ECE course catalog](https://ece.ucdavis.edu/course-catalog) |
| Virginia Tech | Accelerator computing | [Course and training index](https://accel.cs.vt.edu/courses.php) |
| Queen's University / Ottawa / Wilfrid Laurier / McMaster | Ontario East HPC summer school | [2021 GPU programming training archive](https://moodle.cac.queensu.ca/course/index.php?categoryid=4) |
| McMaster / Waterloo / Compute Ontario | Programming GPUs with CUDA | [2026 course](https://training.computeontario.ca/courses/enrol/index.php?id=69) |
| SHARCNET university consortium | GPU programming and GPU utilization | [Course catalog](https://training.sharcnet.ca/courses/course/index.php?categoryid=6), [OpenACC self-paced course](https://training.sharcnet.ca/courses/enrol/index.php?id=44) — some materials require Canadian research credentials |

### Asia and Africa

| Institution | Course / resource | Links and availability |
| --- | --- | --- |
| IIIT Delhi | CSE560 — GPU-oriented parallel computing | [Official course description](https://www.iiitd.ac.in/courserepo/course-full-description.php?course_number=CSE560) — CUDA, OpenCL, GLSL |
| NIT Tiruchirappalli | GPU Computing | [B.Tech CSE curriculum, page 137](https://nitt.edu/home/academics/curriculum/B.Tech-CSE-2023.pdf#page=137) — indexed syllabus, PDF not visually checked |
| Amrita Vishwa Vidyapeetham | M.Tech GPU Architecture and Programming | [Official syllabus](https://www.amrita.edu/course/mtech-ai-gpu-architecture-and-programming/) — CUDA, OpenCL, architecture, lab work |
| Pandit Deendayal Energy University | Introduction to GPU-based computation lab | [Curriculum, page 104](https://api.pdeu.ac.in/pdpu/resources/ict-course-structure.pdf#page=104) — indexed syllabus, PDF not visually checked |
| Dr. Babasaheb Ambedkar Marathwada University | CSEP-578 HPC lab | [M.E./M.Tech curriculum, page 59](https://www.bamu.ac.in/media/cuzawipc/revis-me-mtech-cse-25-26.pdf#page=59) — indexed syllabus, PDF not visually checked |
| University of Tehran | Parallel Programming | [Student coursework](https://github.com/AmirhosseinRHT/Parallel-Programming-Course-Projects) |
| Shiraz University | GPGPU Programming | [Teaching-assistant code and assignments](https://github.com/amirsojoodi/GPGPU-Course) |
| North South University, Bangladesh | MSc High Performance Parallel Computing Lab | [Curriculum, page 22](https://www.northsouth.edu/newassets/images/mat/curriculum-msc-amsc.pdf#page=22) — indexed syllabus, PDF not visually checked |
| Rhodes University, South Africa | Honours GPU Programming | [Official course](https://www.ru.ac.za/computerscience/studying/postgraduate/honours/gpuprogramming/) — hands-on assignments |
| NITheCS / southern African academic collaborators | SATACS parallel computing course | [Training catalog](https://nithecs.ac.za/training/courses/satacs-courses) — CUDA module and project work |

## Additional international GPU dissertations and thesis archives

| Institution | Research | Source |
| --- | --- | --- |
| Northeastern University | Improving the Virtual Memory Efficiency of GPUs, 2021 | [Dissertation PDF](https://repository.library.northeastern.edu/files/neu%3Abz617m27c/fulltext.pdf#page=8) — TLB management and page migration; indexed PDF not visually inspected |
| Syracuse University | GPU Resource Optimization and Scheduling for Shared Execution Environments — Ryan Seamus Luley | [Open dissertation](https://surface.syr.edu/etd/1243/) |
| Clemson University | Shared Virtual Memory study and performance optimization — Bennett Cooper | [Dissertation](https://open.clemson.edu/all_dissertations/4344/) — AMD SVM, Linux HMM and APUs |
| Karlsruhe Institute of Technology | Fair Scheduling of GPU Computation Time in Virtualized Environments | [Thesis description](https://os.itec.kit.edu/97_3316.php) — paravirtual and nested scheduling prototypes |
| National and Kapodistrian University of Athens | Evaluation and Performance Optimization of Virtual Memory Support for GPUs | [Open thesis record](https://pergamos.lib.uoa.gr/en/item/uoadl%3A5370592) — modification of NVIDIA UVM kernel driver and native page sizes |
| IT University of Copenhagen | Collocation and Memory Estimation for Efficient GPU Resource Management in Deep Learning Training | [PhD thesis record](https://researcher.itu.dk/p/en/research-outputs/collocation-and-memory-estimation-for-efficient-gpu-resource-mana) |
| University of Rochester | Fair, protected OS-level scheduling for fast computational accelerators | [PhD dissertation record](https://urresearch.rochester.edu/institutionalPublicationPublicView.action?institutionalItemVersionId=28875) |
| University of Texas at El Paso | Runtime Pipeline I/O Scheduling System for GPU-Based Heterogeneous Architectures — Julio Cesar Olaya | [Thesis record](https://scholarworks.utep.edu/open_etd/1311/) |
| University of Pittsburgh | GPU-keyword theses and dissertation catalog | [Search results](https://d-scholarship.pitt.edu/catalog?f%5Bkeyword_sim%5D%5B%5D=GPU&f%5Blanguage_sim%5D%5B%5D=English&locale=en&per_page=50&search_field=date_created_tesim&sort=title_ssi+asc&view=masonry) |

## Additional simulator and course discovery resources

- [MGPUSim](https://github.com/beneslami/MGPUSim) — multi-GPU architecture simulator.
- [MacSim](https://github.com/gthparch/macsim) — Georgia Tech trace-driven CPU/GPU architecture simulator.
- [NVIDIA existing university courses directory](https://developer.nvidia.com/educators/existing-courses) — external directory for further university discovery.

### Prioritize for practical GPU engineering

For CUDA assignments and performance experiments: Luxembourg, DIKU, Saarland, Colorado State, Brno, Shiraz, and FAU.

For Linux GPU driver and system engineering: the Athens UVM thesis, Clemson SVM/HMM dissertation, Northeastern GPU virtual memory thesis, KIT virtualization thesis, Syracuse resource scheduling dissertation and Rochester OS scheduling dissertation.

Scope: broad search across public course pages, repositories and thesis catalogs, not a complete census of all universities. Student repositories are not official starter code unless expressly identified. Indexed PDF links are retained as discovery leads; their full contents have not been analyzed. Some institutions are highly regarded in computing, despite being outside the usual short list of globally famous universities. No PDFs or third-party source code have been copied into this repository.

## Windows GPU validation, WinDbg and WDDM — training and practical labs

Collected 2026-12-05. No complete publicly accessible course dedicated solely to WinDbg GPU-driver validation was established in this search. The following is a practical curriculum assembled from official training, actual hardware certification tests, debugging examples, vendor documentation and open test source. These are distinct categories: HLK certifies device/driver behavior; WinDbg examines CPU-side kernel or user-mode state; GPUView traces execution; DRED and vendor GPU dumps capture GPU fault evidence; graphics API conformance tests exercise API contracts rather than WDDM certification.

### WinDbg prerequisite courses

| Resource | Scope |
| --- | --- |
| [Microsoft WinDbg installation](https://learn.microsoft.com/en-us/windows-hardware/drivers/debugger) | Debugger setup |
| [Windows debugging setup](https://learn.microsoft.com/en-us/windows-hardware/drivers/debugger/getting-set-up-for-debugging) | Host and target configuration |
| [Echo driver step-by-step lab](https://learn.microsoft.com/en-us/windows-hardware/drivers/debugger/debug-universal-drivers---step-by-step-lab--echo-kernel-mode-) | Kernel driver breakpoints, execution and inspection |
| [SysVAD driver lab](https://learn.microsoft.com/en-us/windows-hardware/drivers/debugger/debug-universal-drivers--kernel-mode-) | Another hands-on kernel-mode driver example |
| [Analyze kernel dumps using WinDbg](https://learn.microsoft.com/en-us/windows-hardware/drivers/debugger/analyzing-a-kernel-mode-dump-file-with-windbg) | Postmortem analysis |
| [Microsoft debugging resources and videos](https://learn.microsoft.com/en-us/windows-hardware/drivers/debugger/debugging-resources) | Training index |
| [OST2 Dbg1011](https://ost2.fyi/Dbg1011) | Introductory WinDbg |
| [OST2 Dbg2011](https://p.ost2.fyi/courses/course-v1%3AOpenSecurityTraining2%2BDbg2011_WinDbg2%2B2021_v1/about) | Intermediate WinDbg |
| [OST2 Dbg3011](https://ost2.fyi/Dbg3011) | Advanced WinDbg |
| [WinTrac Windows Kernel Debugging](https://www.wintrac.com/courses/wkd.asp) | Commercial hands-on WinDbg labs |
| [WinTrac Windows Driver Development](https://www.wintrac.com/courses/wdd.asp) | Commercial development, testing, deployment labs |
| [OSR Kernel Debugging and Crash Analysis](https://www.osr.com/seminars/kernel-debugging/) | Commercial kernel course |
| [TrainSec Mastering WinDbg](https://trainsec.net/courses/mastering-windbg/) | Commercial debugging course |
| [Microsoft WinDbg Samples](https://github.com/microsoft/WinDbg-Samples) | Extension and script source |
| [Microsoft Windows Driver Samples](https://github.com/microsoft/Windows-driver-samples) | Buildable driver examples |
| [Windows Driver Kit](https://learn.microsoft.com/en-gb/windows-hardware/drivers/download-the-wdk) | Build and debugging tools |

OST2, OSR and TrainSec links are carried over from the prior WinDbg research; course availability and pricing were not rechecked during this follow-up.

### WDDM architecture and kernel validation

| Resource | What to study |
| --- | --- |
| [Display, graphics and compute accelerator driver documentation](https://learn.microsoft.com/en-us/windows-hardware/drivers/display) | WDDM and MCDM overview |
| [WDDM architecture and version history](https://learn.microsoft.com/en-us/windows-hardware/drivers/display/windows-vista-display-driver-model-design-guide) | OS and vendor driver responsibilities |
| [Kernel-mode testing of WDDM features](https://learn.microsoft.com/en-us/windows-hardware/drivers/display/kernel-mode-testing-of-wddm-features) | WDDM 3.2 kernel-only test infrastructure introduced in Windows 11 24H2 |
| [WDDM debugging tips](https://learn.microsoft.com/en-us/windows-hardware/drivers/display/debugging-tips-for-wddm-drivers) | Watchdog logs and graphics debugging |
| [WDDM feature query / dxgkdx](https://learn.microsoft.com/en-us/windows-hardware/drivers/display/querying-wddm-feature-support-and-enablement) | Inspect feature availability with debugger extension |
| [VidMm and VidSch](https://learn.microsoft.com/en-us/windows-hardware/drivers/display/video-memory-management-and-gpu-scheduling) | Video memory and GPU scheduler contracts |
| [GPU virtual address](https://learn.microsoft.com/en-us/windows-hardware/drivers/display/gpu-virtual-address) | Per-process GPU virtual addressing |
| [GpuMmu model](https://learn.microsoft.com/en-us/windows-hardware/drivers/display/gpummu-model) | GPU page tables |
| [Residency overview](https://learn.microsoft.com/en-us/windows-hardware/drivers/display/residency-overview) | Allocation residency |
| [GPU preemption](https://learn.microsoft.com/en-us/windows-hardware/drivers/display/gpu-preemption) | Interruption and scheduler requirements |
| [TDR architecture](https://learn.microsoft.com/en-us/windows-hardware/drivers/display/timeout-detection-and-recovery) | Reset and recovery |
| [TDR changes in Windows 8 and later](https://learn.microsoft.com/en-us/windows-hardware/drivers/display/tdr-changes-in-windows-8) | Engine-specific resets and resubmission |
| [Thread synchronization and TDR](https://learn.microsoft.com/en-us/Windows-hardware/drivers/display/thread-synchronization-and-tdr) | Callback ordering and reset synchronization |
| [TDR debuggability improvements](https://learn.microsoft.com/en-us/windows-hardware/drivers/display/tdr-debuggability-improvements) | Driver-provided diagnostic state |
| [Testing and debugging TDR](https://learn.microsoft.com/en-us/windows-hardware/drivers/display/tdr-registry-keys) | Controlled timeout tests; developer-only settings |
| [GPUView installation](https://learn.microsoft.com/en-us/windows-hardware/drivers/display/installing-gpuview) | ETW analysis setup |
| [GPUView usage](https://learn.microsoft.com/en-us/windows-hardware/drivers/display/using-gpuview) | Queue activity, command start/end, delays and synchronization |

### Hardware Lab Kit (HLK) setup, execution and automation

| Resource | Practical skill |
| --- | --- |
| [Windows HLK downloads and documentation](https://learn.microsoft.com/en-us/windows-hardware/test/hlk/) | Select kit, playlist and supplemental content |
| [Graphics adapter/chipset test prerequisites](https://learn.microsoft.com/en-us/windows-hardware/test/hlk/testref/graphic-adapter-or-chipset-testing-prerequisites) | Hardware, software and supported configurations |
| [Install controller and studio](https://learn.microsoft.com/en-us/windows-hardware/test/hlk/getstarted/step-1-install-controller-and-studio-on-the-test-server) | Physical test server setup |
| [HLK controller](https://learn.microsoft.com/en-us/windows-hardware/test/hlk/user/hlk-controller) | Test infrastructure |
| [HLK studio](https://learn.microsoft.com/en-us/windows-hardware/test/hlk/user/hlk-studio) | Project and test selection |
| [Select and run tests](https://learn.microsoft.com/en-us/windows-hardware/test/hlk/getstarted/step-6-select-and-run-tests) | Execute applicable certification playlist |
| [View results and logs](https://learn.microsoft.com/en-us/windows-hardware/test/hlk/getstarted/step-7-view-test-results-and-log-files) | Inspect actual pass/fail evidence |
| [Results tab](https://learn.microsoft.com/en-us/windows-hardware/test/hlk/user/hlk-studio---results-tab) | Diagnostic logs and crash dumps |
| [Troubleshoot HLK test failures](https://learn.microsoft.com/en-us/windows-hardware/test/hlk/user/troubleshooting-windows-hlk-test-failures) | Distinguish infrastructure, test assertion and system crash |
| [HLK troubleshooting resources and video demonstrations](https://learn.microsoft.com/en-us/windows-hardware/test/hlk/user/troubleshooting-windows-hlk) | Failure investigation training |
| [HLK automation tool](https://learn.microsoft.com/en-us/windows-hardware/test/hlk/user/hlk-automation-tool) | Scripted test orchestration |
| [HLK setup troubleshooting](https://learn.microsoft.com/en-us/windows-hardware/test/hlk/user/troubleshooting-windows-hlk-setup) | Installation failure analysis |
| [HLK support](https://learn.microsoft.com/windows-hardware/test/hlk/user/windows-hlk-support) | Collect diagnostic artifacts |
| [Full Device.Graphics test catalog](https://learn.microsoft.com/en-us/windows-hardware/test/hlk/testref/device-graphics-tests) | Full publicly documented graphics test index, including compute, display, memory, scheduler, power and video tests |

### Actual GPU driver validation tests

| Official test | Invariant or failure class |
| --- | --- |
| [SimulatePreemption TDR](https://learn.microsoft.com/en-us/windows-hardware/test/hlk/testref/86be5032-cfcd-4ee5-a515-0e3ebc0cb6f4) | Deliberately exercise timeout recovery |
| [Scheduler stress: No PrePatching](https://learn.microsoft.com/en-us/windows-hardware/test/hlk/testref/b47f388d-afa0-482f-9ad3-c6a87f08ae46) | GPU-bound concurrent workloads, paging and preemption |
| [Scheduler stress: AlwaysRepatch](https://learn.microsoft.com/en-us/windows-hardware/test/hlk/testref/18c9ab8b-ee67-47c4-950c-20eafd9ffbdc) | Stress DMA patching paths on applicable legacy drivers |
| [TestPreemptionGranularity](https://learn.microsoft.com/en-us/windows-hardware/test/hlk/testref/7772c094-51e5-4d6b-8064-3c15e246e9e4) | Supported preemption boundary |
| [Long-running graphics packet expects TDR](https://learn.microsoft.com/en-us/windows-hardware/test/hlk/testref/a0f06bc3-82d6-4000-8057-9fa2549c473a) | Timeout detection under slow execution |
| [Multiple TDR graphics lockout and recovery: enumerated adapter](https://learn.microsoft.com/en-us/windows-hardware/test/hlk/testref/50353b03-236f-4cd0-ae30-34523342d769) | Repeated timeout behavior |
| [Multiple TDR graphics lockout and recovery: NULL adapter](https://learn.microsoft.com/en-us/windows-hardware/test/hlk/testref/83406522-6127-4bd1-8ae5-809556767703) | Repeated timeout behavior with alternate adapter selection |
| [Two-device TDR test](https://learn.microsoft.com/en-us/windows-hardware/test/hlk/testref/575d868d-b89a-48f7-b356-1c9f8c371a6f) | Isolation of another application's work |
| [GPU page fault: Induce Fault 12](https://learn.microsoft.com/en-us/windows-hardware/test/hlk/testref/c1e0f25d-fd63-486e-a6c4-f03c28dfe116) | Recovery from invalid GPU virtual addresses |
| [WDDM Sync Test](https://learn.microsoft.com/en-us/windows-hardware/test/hlk/testref/12b4814c-7d34-47f8-9b91-5b86ce73f610) | GPU resource read/write synchronization |
| [Graphics runtime power management](https://learn.microsoft.com/en-us/windows-hardware/test/hlk/testref/d8fd9f76-7273-4133-a185-ca979886bb45) | Runtime power component behavior |
| [WDDM BVT2](https://learn.microsoft.com/en-us/windows-hardware/test/hlk/testref/f8507670-c532-4d36-ac3b-a5bdc14e30cd) | Basic graphics functionality and stability |
| [WDDM WSSections](https://learn.microsoft.com/en-us/windows-hardware/test/hlk/testref/3c3c1106-192a-4285-b7fa-ed57c3764096) | Shared executable sections |
| [WDDM FlipQueue](https://learn.microsoft.com/en-us/windows-hardware/test/hlk/testref/d2caf4f2-73f2-48ec-a03b-b6870ba8d518) | Presentation queue |
| [WDDM PresentStats](https://learn.microsoft.com/en-us/windows-hardware/test/hlk/testref/11db634c-6fa6-4733-ad91-82eedc544add) | Presentation statistics |
| [WDDM Overlay](https://learn.microsoft.com/en-us/windows-hardware/test/hlk/testref/7cbc46ba-9b13-4970-aba4-7ca1f585668f) | Overlay behavior |
| [WDDM Blt](https://learn.microsoft.com/en-us/windows-hardware/test/hlk/testref/a3a9aab0-484b-44b9-8e0e-c8873f2b4797) | Graphics copy behavior |
| [Verify device driver is WDDM](https://learn.microsoft.com/en-us/windows-hardware/test/hlk/testref/fe14601e-d04c-4ad8-af8f-8fa09618a03d) | Driver model validation |
| [Windows system check for WDDM](https://learn.microsoft.com/en-us/windows-hardware/test/hlk/testref/10b2bc42-88f2-4b60-b1d0-a5f43a49aa0f) | System-level WDDM requirement |

The full graphics catalog also lists TestEngineReset, TestEviction, TestDefrag, TestHighPriorityOverLowPriority, TestTransfer, TestYield, SimulateVSync TDR, additional compute/graphics TDR variants and paravirtualization tests. Use the catalog to find their references and the applicable HLK release playlist; not all tests apply to every driver or device. Older WDDM tests are retained as historical learning material.

### WinDbg crash analysis and driver verification

| Resource | Failure class |
| --- | --- |
| [0x116 VIDEO_TDR_FAILURE](https://learn.microsoft.com/en-us/WINDOWS-HARDWARE/DRIVERS/debugger/bug-check-0x116---video-tdr-failure) | Failed GPU timeout recovery |
| [0x117 VIDEO_TDR_TIMEOUT_DETECTED](https://learn.microsoft.com/en-us/windows-hardware/drivers/debugger/bug-check-0x117---video-tdr-timeout-detected) | Adapter timeout live dump |
| [0x119 VIDEO_SCHEDULER_INTERNAL_ERROR](https://learn.microsoft.com/windows-hardware/drivers/debugger/bug-check-0x119---video-scheduler-internal-error) | Scheduler invariant violation |
| [0x10E VIDEO_MEMORY_MANAGEMENT_INTERNAL](https://learn.microsoft.com/en-us/windows-hardware/drivers/debugger/bug-check-0x10e---video-memory-management-internal) | Video memory manager invariant violation |
| [0x141 VIDEO_ENGINE_TIMEOUT_DETECTED](https://learn.microsoft.com/en-us/windows-hardware/drivers/debugger/bug-check-0x141---video-engine-timeout-detected) | Engine timeout live dump |
| [Complete bug check code reference](https://learn.microsoft.com/en-us/windows-hardware/drivers/debugger/bug-check-code-reference2) | Includes DMA verifier failure and other kernel faults |
| [Driver Verifier](https://learn.microsoft.com/en-us/windows-hardware/drivers/devtest/driver-verifier) | Runtime contract checking |
| [Graphics driver verifier details](https://learn.microsoft.com/en-us/troubleshoot/windows-server/performance/use-driver-verifier-to-identify-issues) | Graphics-specific restrictions and gdikdx.verifier |
| [WinDbg !verifier](https://learn.microsoft.com/windows-hardware/drivers/debuggercmds/-verifier) | Inspect verifier state and fault injection records |
| [Static and dynamic verification tools](https://learn.microsoft.com/en-us/windows-hardware/drivers/devtest/static-and-dynamic-verification-tools) | CodeQL and runtime verification |
| [Driver verification log](https://learn.microsoft.com/en-us/windows-hardware/drivers/develop/creating-a-driver-verification-log) | Certification evidence |

### GPU fault reproduction, source code and vendor labs

| Resource | Practical exercise |
| --- | --- |
| [Microsoft DirectX Debugging Tools](https://github.com/microsoft/DirectX-Debugging-Tools) | WinDbg DRED JavaScript extension and broken ModelViewer example; archived repository |
| [DRED fault diagnosis](https://learn.microsoft.com/en-us/windows/win32/direct3d12/use-dred) | Breadcrumbs and GPU page-fault reporting |
| [DRED specification](https://github.com/Microsoft/DirectX-Specs/blob/master/d3d/DeviceRemovedExtendedData.md) | Design and diagnostic data contracts |
| [D3D12 GPU dumps specification](https://github.com/microsoft/DirectX-Specs/blob/master/d3d/D3D12GpuDumps.md) | Application GPU-dump design; check platform support before use |
| [D3D12 Debug Layer](https://learn.microsoft.com/en-us/windows/win32/direct3d12/understanding-the-d3d12-debug-layer) | API misuse detection |
| [GPU-based validation](https://learn.microsoft.com/da-dk/windows/win32/direct3d12/using-d3d12-debug-layer-gpu-based-validation) | GPU-side API validation; not WDDM certification |
| [Enable GPU-based validation API](https://learn.microsoft.com/en-us/windows/win32/api/d3d12sdklayers/nf-d3d12sdklayers-id3d12debug3-setenablegpubasedvalidation) | Programmatic validation configuration |
| [Microsoft GDC video: D3D12 Performance Tuning and Debugging with PIX and GPU Validation](https://learn.microsoft.com/en-us/shows/gdc-2017/gdc2017-003) | Recorded instruction |
| [PIX TDR debugging](https://learn.microsoft.com/en-us/windows/pix/gpu-captures/tdr-debugging) | Device removal capture and analysis |
| [PIX GPU captures](https://learn.microsoft.com/en-us/windows/win32/direct3dtools/pix/articles/gpu-captures/pix-gpu-captures) | Frame-level diagnosis |
| [NVIDIA Aftermath crash dump tutorial](https://docs.nvidia.com/nsight-aftermath/UserGuide/gpu-crash-dump-setting-up.html) | Capture and inspect GPU crash dumps |
| [NVIDIA Aftermath source samples](https://github.com/NVIDIA/nsight-aftermath-samples) | GPU crash collection and decoding |
| [NVIDIA D3D12 Aftermath sample instructions](https://github.com/NVIDIA/nsight-aftermath-samples/blob/master/D3D12HelloNsightAftermath/README.md) | Build and test deliberate GPU crash examples; check supported GPU/driver requirements |
| [AMD Radeon GPU Detective tutorial](https://gpuopen.com/learn/rgd_1_0_tutorial/) | GPU crash reproduction and postmortem analysis |
| [AMD Radeon GPU Detective manual](https://gpuopen.com/manuals/rgd_manual/) | Current tool workflow and supported devices |
| [AMD Driver Experiments](https://gpuopen.com/learn/rdts-driver-experiments/) | Controlled driver configuration experiments |
| [Intel PTI for GPU](https://github.com/intel/pti-gpu) | Performance profiling and instrumentation; check Windows support by tool |
| [Khronos Vulkan/OpenGL conformance test source](https://github.com/KhronosGroup/VK-GL-CTS) | Open graphics API test implementations |
| [Vulkan CTS build and execution instructions](https://github.com/KhronosGroup/VK-GL-CTS/blob/main/external/vulkancts/README.md) | Run and interpret conformance tests |
| [OpenCL conformance tests](https://github.com/KhronosGroup/OpenCL-CTS) | Compute API conformance |
| [Microsoft KMDOD sample](https://github.com/microsoft/Windows-driver-samples/tree/main/video/KMDOD) | Display-only kernel miniport, not a full compute driver |
| [Microsoft Indirect Display sample](https://github.com/microsoft/Windows-driver-samples/tree/main/video/IndirectDisplay) | Indirect display driver |
| [NVIDIA CUDA samples](https://github.com/NVIDIA/cuda-samples) | Workload examples only; NVIDIA explicitly states these are not a CUDA validation suite |

The KMDOD and Indirect Display paths are carried forward from previous research.

### Suggested lab sequence with evidence requirements

1. Build the Echo driver and establish WinDbg host-to-target debugging. Save a breakpoint transcript and symbol information.
2. Establish an HLK controller and physical target, choose the matching kit and graphics playlist, and record OS build, driver version, GPU model, test ID and baseline logs.
3. Capture a normal workload in GPUView. Identify submission, scheduling and completion events before testing failure behavior.
4. Run applicable preemption, scheduler stress and sync tests. Preserve the HLK log and ETW trace, and compare expected and observed completion behavior.
5. Run a supported TDR or GPU page-fault exercise only on a dedicated recoverable test system. Save the HLK result, Windows dump or live dump, GPUView trace and any supported vendor GPU dump.
6. Use WinDbg to analyze the OS-side failure. Use DRED or a vendor GPU dump separately to establish GPU-side progress. Do not treat the last reported breadcrumb or the blamed driver module as conclusive proof of root cause.
7. Repeat the same test on a baseline and candidate driver, changing one variable at a time. Record reproduction rate, test outcomes and diagnostic differences.

Safety and scope: Driver Verifier, timeout injection and test workloads can crash or reboot the target. Use a recoverable dedicated Windows machine, not a daily-use OS installation. Do not disable TDR as a permanent fix. Full HLK certification requires compatible controller/target configurations, supported GPU features, appropriate test content and the official playlist. Some vendor samples require newer hardware or drivers; no tests were executed on the user's GPU. This is a public training/resource index, not a guarantee of access to vendor-internal validation courses or a complete census of every test case.

## Historical GPU research and driver failures (pre-2020)

The historical section filters original research and bug reports/fixes through 31 December 2019. The original modern resource index above is preserved.

- [GPU doctoral dissertations, historical papers and thesis archives](historical/pre-2020-theses.md)
- [Linux GPU driver bugs, primary patches and mailing-list evidence](historical/linux-gpu-bugs.md)
- [Windows GPU driver bugs, Microsoft hotfixes and vendor issue IDs](historical/windows-gpu-bugs.md)
- [C++ ownership exercise — TODOs, test harness](historical/ownership_exercise.cpp)
- [C++ reset-state exercise — TODOs, test harness](historical/reset_exercise.cpp)

Evidence notes distinguish inspected PDF body pages, repository records, code diffs, maintainer summaries, official fixed/known issue status and unverified leads. Historical Windows kernel source is not assumed available. Ten teaching diagrams are embedded in the two bug documents; numerical models are not actual hardware traces. No GPU tests were executed. This collection is not exhaustive.

## Per-bug numerical training worksheets (32 historical cases)

- [Research and evidence protocol](historical/worksheets/research-protocol.md)
- [Linux worksheets L01–L15](historical/worksheets/linux-worksheets.md)
- [Windows worksheets W01–W17](historical/worksheets/windows-worksheets.md)

Each case includes two independent numerical/state exercises, a transfer exercise outside GPU systems, phrase extraction, source and evidence level, verification steps, pending research and failure predictions. All sample measurements are synthetic; no solutions are supplied. The page-lock case L10 additionally examines the earlier recursive-lock objection, later patch, and CI application status. No hardware tests have been executed.


## IIT Kanpur CS623 2026 mid-semester bug studies

- [Seven separate bug case studies mapped to the 19 September 2026 exam](cs623-2026-midsem-bugs/README.md)
- [Evidence ledger and unresolved conflicts](cs623-2026-midsem-bugs/evidence-ledger.md)
- [Local reproduction plan and progress](cs623-2026-midsem-bugs/local-reproduction.md)

The question-to-bug mapping distinguishes direct relevance from adjacent cases. No local reproductions are claimed until logs are committed.


## IIT Kanpur CS623 2026 mid-semester bug studies

- [Seven question-to-bug mappings, with corrected branch-divergence analysis](cs623-2026-midsem-bugs/README.md)
- [Reproducer source pack and exact run commands](cs623-2026-midsem-bugs/reproducers/README.md)
- [Evidence ledger and unresolved source conflicts](cs623-2026-midsem-bugs/evidence-ledger.md)

The reproducer sources are staged but are not claimed to have run on local hardware.


## GPU bug hunt — additional upstream defects

- [GPU bug catalogue: 104 additional upstream issue records](gpu-bug-hunt/README.md)
- [Triton compiler and kernel defects](gpu-bug-hunt/triton-issues.md)
- [Synchronization, memory lifetime and races](gpu-bug-hunt/synchronization-and-memory.md)
- [Local reproduction priorities for GTX 1650 sm_75](gpu-bug-hunt/local-priorities.md)

The catalogue separates author reports, independent reproductions, merged fixes, open fixes and contract/robustness issues. No new local reproductions are claimed.


## Framework and application GPU bug cases

- [PyTorch, JAX and gsplat defects](gpu-bug-hunt/framework-issues.md)
- [Small reproduction candidates](gpu-bug-hunt/reproduction-candidates.md)

These include open reports and proposed fixes. The status of each fix is recorded separately from the issue's state.


- [Additional Triton compiler failures found on 2026-12-05](gpu-bug-hunt/recent-triton-discoveries.md)


## More GPU library defects

- [FlashAttention CUDA correctness and synchronization](gpu-bug-hunt/flash-attention.md)
- [CUTLASS / CuTe DSL races and wrong-code](gpu-bug-hunt/cutlass-and-cute.md)
- [vLLM, FlashInfer and xFormers defects](gpu-bug-hunt/serving-and-attention-libraries.md)


## Hands-on personal-laptop GPU puzzles

Eight original exercises, with faulty CUDA/C++ programs, numerical worksheets and run commands. They target the recorded GTX 1650 / sm_75 / CUDA 12.4 environment; the baseline must be checked on the machine before running. [Open the puzzle pack](laptop-puzzles/README.md).
