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
