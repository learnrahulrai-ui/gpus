# Credit accounting for xe's G2H ring, written in Rattle

**Status: written, not yet checked.** Rattle's compiler must be built from
source first (its README: four to six hours on 12 cores and 32 GiB; this
container has 4 cores and 15 GiB). Until it runs, no claim below is verified.

## Why this crate

Rattle's library already has a ring buffer with full functional proofs
(`library/third_party/rust/std/src/collections/vec_deque.rt`), so writing
another would repeat their work. This crate instead takes the rule that xe's
GuC CT code broke (see `../xe-g2h-credits/README.md`) and makes it part of a
type, so that breaking it is a build failure.

## What it says

`Credits` keeps xe's two numbers: free credit, and replies owed. Its ghost
fields, which exist only in proofs, are rules every value must obey:

- `counted`: owed replies plus free credit never exceed capacity, since each
  owed reply holds some credit. This also rules out overflow of the count.
- `settled`: if nothing is owed, all credit is free.

Methods mirror xe: `reserve` (g2h_has_room then __g2h_reserve_space),
`release` (__g2h_release_space), `stop` (guc_ct_change_state to STOPPED), and
`retry_would_spin`, whose contract says xe's retry loop can never reach its
spinning state for any send smaller than capacity.

`release` asks its caller to prove that a reply returns credit that was set
aside for it, and that a last reply returns all of it. xe does not track sizes
per reply; it trusts that each reply returns its own reservation. That trust is
this precondition.

## Check

```sh
./check.sh /path/to/rattle-checkout/rattle
```

Expected: `fixed` builds; `xe` (our `stop` minus its line that returns credit,
as in xe today) fails, with an open goal for `settled`. If `xe` builds, a rule
here is too weak, and that is a finding too.
