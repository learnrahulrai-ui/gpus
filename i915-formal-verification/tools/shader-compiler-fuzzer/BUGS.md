# Bugs found in Jay (Intel's new shader compiler in Mesa), tree f725b21c8d5c (2026-12-23)
| id | what goes wrong | where | smallest program / seed | fix commit (local) |
|---|---|---|---|---|
| 1 | upper half of a 32x32 multiplication, instruction under a condition: gives LOWER half | jay_simd_width.c, jay_add_predicate() returns a new copy, code marks old one | seed 519 | wip 1 |
| 2 | 64-bit constant 0x80000000..0xffffffff gets sign extended | jay_opt_propagate.c | seed 4771 | wip 2 |
| 3 | ballot(condition which is same for all lanes) counts sleeping lanes | jay_from_nir.c optimize_ballot | -g 1328, 356 | wip 3 |
| 4 | ballot inside if/loop counts lanes from outside: compare merged into earlier block | jay_opt_propagate.c propagate_cmod | -g 4130, 4554 | wip 4 |
| 5 | compiler crashes (segfault in release): unpack_32_2x16(cond ? const : const) | nir constant folding makes a vector select, jay can't | 1053, -g 4100 | wip 5, 5b |
| 6 | ballot used as shift count / cut to 16 bit: reads r0 instead of flag | jay_opt_propagate.c + jay_lower_to_16b.c (UNPACK removed by renaming) | -g 3586, -g -f -a 1126 | wip 6 |
| 7 | NOT of a constant 0 is lost (64-bit ~uint64(bool)) | jay_opt_propagate.c propagate_not | 2625 | wip 7 |
| 8 | flag as input of a three-input instruction: illegal encoding | jay_opt_propagate.c | -g 1317 | wip 8 |
| 9 | shuffle of a uniform 16-bit value copies 32 bits, overwrites neighbour | jay_from_nir.c | -g 2418 | wip 9 |
| 10 | RACE: waits forgotten at loop exit / after uniform if, because jay_opt_predicate removed the jump | jay_lower_scoreboard.c | -h 1234, 848 | wip 10 |
| 11 | RACE: a skipped (shot down) send does not wait for old owner of its token | jay_lower_scoreboard.c | fuzz/t0.cpp, -H 965 | wip 11 |
| 12 | a constant "yes" is put where a mask for all lanes is expected, so a single lane counts | jay_opt_propagate.c, propagate_forwards() | -6 -g 57738 | - |
| 13 | upper half of a value in an accumulator is taken for unused although it is still read | jay_assign_accumulators.c, source_killed() | -g -i 60 -V 20 50334, 22489, 22571 | - |
| 14 | a comparison for all lanes is merged into a calculation which runs for a single lane | jay_opt_propagate.c, propagate_cmod() | 22491, -g 22491 | - |
| 15 | constant as third input of a dot product or bit field extract, which the hardware takes in another way | jay_lower_pre_ra.c, lower_immediates() | only read in the code | - |
| 16 | "absolute value" of a constant goes wrong when the constant is put into the instruction | jay_opt_propagate.c, propagate_forwards() | only read in the code | - |

Entries 12 to 16 were noted later. "wip" in the last column is trial work to find causes. It is in
`shader-compiler/new-compiler-trial-repairs/`, for study only, not for submission.
