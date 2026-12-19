# Machine-checked theorems about xe's reply-room protocol (AnTT)

**Status: checked.** `./check.sh /path/to/rattle-checkout` runs AnTT with no
cache; all 17 declarations are admitted, exit status 0. AnTT is the proof
assistant that ships with Anthropic's Rattle (github.com/anthropics/rattle).

TLC (`../xe-g2h-credits`) checked small capacities only. These theorems hold
for every capacity and every send size.

## What is modelled

A channel state is its free room and a list holding the room set aside for
each pending reply. `send n f p` follows xe's send path
(`__guc_ct_send_locked`, `guc_ct_send_wait_for_retry`):

- if more room is free than `n`, set `n` aside and finish;
- if not, and a reply is pending, read it, give its room back, retry;
- if not, and nothing is pending, xe's wait returns at once and nothing frees
  room, so xe retries forever. The model returns `none` for that.

## Theorems

- `sum-append`, `sum-last`: room set aside adds up across lists, and popping
  a last reply takes exactly its room (what `Vec::pop` gives the Rattle crate).
- `send-ends`: if free room plus room set aside equals capacity, every send
  smaller than capacity ends.
- `xe-trace`: from an idle channel of capacity `c`, a send of `k` succeeds and
  keeps that rule; stopping as xe does (forget pending replies, keep their
  room set aside) breaks it; a send of `c - k` then spins forever; after a
  stop that returns all room (our kernel fix), that same send ends.

- `step-keeps`, `run-keeps`: reserving, reading a reply, and our fixed stop
  each keep that rule, so any history of them, of any length, keeps it.
- `always-ends`: our fix's whole guarantee. After any history from an idle
  channel, every send smaller than capacity ends.

## Checking that the checker can say no

Two false claims were added in a copy and both were rejected: that xe's loop
ends after xe's stop (which `xe-trace` proves false), and that the loop ends
whatever state it starts in.

`negative-xe-stop.antt.txt` adds xe's stop as a fourth operation. AnTT then
rejects `step-keeps` at exactly that case ("the goal does not follow"), and
so does not admit `run-keeps` or `always-ends`. To rerun it, copy it over
`Lib.antt` in a scratch copy and run the same check.

## Limits

This is a model of xe's code, written by reading it; nothing ties it to the C
mechanically. Concurrency is not modelled: replies are read one at a time by
the sender itself, as xe's retry path does when it calls dequeue_one_g2h().
