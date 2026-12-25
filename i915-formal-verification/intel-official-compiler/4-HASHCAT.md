# A real program is hit: hashcat misses passwords

State on 24 December 2026. Not reported yet. Not run on a real Intel chip yet: final machine code was executed in my model of an Arc A-series chip.

## Words first

- **hashcat**: best-known open program to recover lost passwords. It has a list of words, turns each word into its checksum ("hash") and compares it with
  the hash it was given. It uses the graphics chip because that is fast.
- **Rule**: "also try this word in capital letters", "also try it backwards". Rule for backwards is called `r`.
- **IGC**: Intel's official compiler. It sits inside Intel's driver and turns hashcat's programs into machine code of Intel's chip.

## What happens

I took hashcat's own, unchanged MD5 program (version 6.2.6, as Ubuntu ships it; `m00000_a0-optimized.cl`, function `m00000_s04`), let Intel's compiler translate it,
and asked it for 32 passwords, 1 to 31 letters long. Each time the word itself was in the word list.

| Intel's compiler | without rule | rule "backwards" |
|---|---|---|
| Ubuntu graphics archive, 2.43.10 | 32 of 32 found | **17 of 32 found** |
| Arch Linux, 2.44.5 | 32 of 32 | **17 of 32** |
| conda, 2.43.11 | 32 of 32 | **17 of 32** |
| Debian, 2.40.14 | 32 of 32 | **17 of 32** |
| my build of today's source, untouched | 32 of 32 | **17 of 32** |
| my build of today's source, with repairs | 32 of 32 | 32 of 32 |

Missed are all 15 passwords which are longer than 16 letters, for example `yrettabesrohtcerroc` (word `correcthorsebattery`). hashcat says nothing. It ends with "not
found", and user believes it.

## Why

1. To turn a word around, hashcat swaps bytes inside each block of four letters (`reverse_block` in `inc_rp_optimized.cl`, eight byte swaps in a row).
2. For one of these eight blocks compiler uses same register for old and new letters, and moves letters one after another:

       mov  r76.3:ub  r76.0:ub       letter 1 goes to place 4
       mov  r76.0:ub  r76.3:ub       "letter 4" goes to place 1, but letter 1 is there now
       mov  r76.2:ub  r76.1:ub
       mov  r76.1:ub  r76.2:ub

3. So this block becomes "abba" instead of "dcba".

That is bug 16 (byte swap inside an `if`), see part B of `1-BUG-AND-FIX.md`. Repair: `draft-fix/DRAFT-byte-swap.patch`.

## More than MD5

Rule for backwards uses shared code (`reverse_block`), so every "optimized" hash program that allows rules goes through it. A sweep of 60+ optimized programs shows
this byte-swap shape in each. I confirmed same destroyed block in machine code (not only MD5) for:

- **NTLM** (`m01000`, most used mode in real password work): **proven end to end**. On Arc A-series, with 2.43.10 and 2.44.5, no rule finds all 32, rule "backwards" finds 21 of 32
  and misses every reversed password of 17 letters or more. With repairs: 32 of 32. (NTLM stores a letter in 2 bytes, so its block edge sits a little later than MD5's; same fault, same shape.)
  Machine code also shows same destroyed block on Alder Lake and Battlemage.
- raw **SHA1** (`m00100`): same destroyed block in machine code, on Arc A-series.

So two real hash modes are proven end to end now: MD5 and NTLM. NTLM is what most real password work uses.

## Which chips

Same four instructions are in machine code for Tiger Lake and Alder Lake (Ubuntu 24.04's normal package 1.0.15468, and 2.43.10), Arc A-series (all versions above and
1.0.15468) and Battlemage (2.43.10).

## Try it on a real Intel chip

    printf yrettabesrohtcerroc | md5sum | cut -d' ' -f1 > hash.txt
    echo correcthorsebattery > words.txt
    echo r > rule.txt
    hashcat -m 0 -a 0 -O -D 2 --potfile-disable hash.txt words.txt -r rule.txt

- Right: "Status: Cracked". With this fault: "Status: Exhausted".
- `-O` takes hashcat's fast ("optimized") programs. Without `-O` it takes others, they are not hit.
- Check first that hashcat works at all on that chip: same lines, but `echo : > rule.txt` and hash of `correcthorsebattery` itself. It must say "Cracked".

## How sure is this?

- Sure: machine code. Everybody can repeat it with `ocloc`, no Intel chip needed.
- Sure: with no rule all 32 are found, so model, arguments and MD5 are right. With repaired compiler all 32 are found also with rule.
- Not shown: a run on a real chip.
- Known already? I searched on 24 December: several people report that hashcat misses passwords on Intel's chips, nobody names this cause.

How it was done: `tools/intel-compiler-fuzzer/real/hcrun.py`.
