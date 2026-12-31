# Ready to send

Only a human sends and signs. No agent may do it.

## Sent on 31 December. Do not send again

| What | Link |
|---|---|
| Bug 1, sleeping worker | [answer to Matthew Brost](https://lore.kernel.org/all/3174a507-14de-4c29-88c1-13c6f04919c2@gmail.com/), [version 2](https://lore.kernel.org/all/20261231-gift-1-1231-174212-v2-1-6f6e53567c0b@gmail.com/) |
| Bug 2, userptr | [answer to Matthew Brost](https://lore.kernel.org/all/b5511139-63d6-4740-afe2-c6927fc5960f@gmail.com/), [version 2](https://lore.kernel.org/all/20261231-gift-2-1231-173201-v2-1-e0a8d6f434e0@gmail.com/) |
| Bug 54, lost messages | [report](https://lore.kernel.org/all/1090bb48-924d-4582-b090-1d705f69e931@gmail.com/) |
| Deadline checker `nomiss` misses a late task (not in list of 55) | [report](https://lore.kernel.org/all/27eaa4d2-9526-4390-abe8-de50cd683a7f@gmail.com/) |
| Bug 52, wrong registers | [issue 527](https://github.com/intel/intel-graphics-compiler/issues/527) |
| Bug 15, rotate | [pull request 528](https://github.com/intel/intel-graphics-compiler/pull/528), [TornadoVM](https://github.com/beehive-lab/TornadoVM/issues/1339) |

## Now: answer an automatic reviewer about bug 1

sashiko asked [2 questions](https://lists.freedesktop.org/archives/intel-xe/2026-December/157122.html) about version 2. Make no version 3 before Matthew Brost has answered.

1. **[Open its mail in Gmail](https://mail.google.com/mail/u/0/#search/rfc822msgid%3Asashiko-outbox-293922%40kernel.org)**, on a computer.
2. "Reply all". 3 dots, "Plain text mode". Delete old text below, except its line "On ... wrote:".
3. Paste this below that line, put in your name, press Send:

```text
> Can calling xe_pagefault_wake_worker() from inside a running worker bypass
> flush_workqueue(xe->usm.pagefault_wq) during PCIe FLR preparation?

Yes, but that is not new. A worker also requeues itself after 20 ms, and
the CT is not stopped yet at this point, so a new fault can queue a worker
as well.

> Does this unconditional xe_pagefault_wake_worker() call cause spurious worker
> wakeups and double-queueing on normal multi-fault bursts?

Yes, each costs one look at an empty queue. Without this call, faults which
were put back are serviced one after the other: 323 ms instead of 62 ms for
16 faults of 20 ms with 8 workers (in User Mode Linux).

[your first name]
```

## Next

| When | What |
|---|---|
| Stefano Garzarella agrees, or from 11 January | `send.sh 53`, vsock waits forever |
| Matthew Brost has answered, then 1 every few days | `send.sh 9` (page tables, 6 patches), `55` (MERT), `3` (timeout), `5` (page reclaim), `4` (reply credits) |
| after a test on an AMD chip | `send.sh 6`, video memory, 3 patches |
| Intel has answered 527 or 528, then 1 at a time | compiler reports below |

Texts are short on purpose: 51 to 149 words. In December, repairs on Intel's kernel list had 111 words in their middle case (290 repairs).

## How to send a patch, in a browser

GitHub can open a Linux terminal inside a browser page. Its name is Codespaces. It is free for 120 compute hours each month (60 hours on its smallest machine), and it stops by itself after 30 minutes without use. You install nothing, and you need no mail password: your patch goes out through kernel.org. Use a computer, not a phone.

**Set-up, needed 1 time, about 5 minutes**

1. **[Open a terminal in your browser](https://codespaces.new/learnrahulrai-ui/gpus/tree/claude/awesome-hawking-mf13cx)**. Press "Create codespace". Wait until a line at its bottom ends with `$`.
2. Click into that line, paste this, press Enter:

```bash
git fetch -q origin claude/awesome-hawking-mf13cx && git checkout -q FETCH_HEAD && bash i915-formal-verification/ready-to-send/start.sh
```

It asks your real name and your mail address. kernel.org mails you a code. Paste that code.

**Then, for each patch**

```bash
bash i915-formal-verification/ready-to-send/send.sh 53 --me
```

It gets newest source, shows a patch, lets you sign it with your name, and mails it **only to you**. Read that mail. If you like it, use same line without `--me`: it mails to Linux after you type SEND. With `--dry` nothing is mailed at all.

On your own Linux computer it works in same way: `git clone --depth 1 --branch claude/awesome-hawking-mf13cx https://github.com/learnrahulrai-ui/gpus.git`, then same commands inside folder `gpus`.

Tested on 31 December against a stand-in for kernel.org: set-up, mail to yourself, mail to Linux, and a refusal. Not tested inside a real Codespace.

## Later: other reports for Intel's compiler team

1 at a time, from top to bottom, after Intel has answered 527 or 528.

| Bug | What | Link | Text |
|---|---|---|---|
| 50, 51 | compiler forgets from which lane a value comes | [open filled-in issue](https://github.com/intel/intel-graphics-compiler/issues/new?title=sub_group_broadcast+with+a+constant+lane+loses+its+lane+in+byte+unpack%2C+byte+pack+and+64-bit+sub+%28OpenVINO+mmad.cl+is+hit%29&body=%60%60%60c%0Ar%5Bi%5D+%3D+%28sub_group_broadcast%28a%5Bi%5D%2C+4%29+%3E%3E+8%29+%26+0xff%3B+++%2F%2F+uses+lane+0%0Ar%5Bi%5D+%3D+b%5Bi%5D+-+sub_group_broadcast%28a%5Bi%5D%2C+0%29%3B++++++++++%2F%2F+ulong%3A+each+lane+uses+its+own+a%5Bi%5D%0A%60%60%60%0A%0ANo+hardware+is+needed+to+see+it%3A+with+IGC+2.44.5%2C+lanes+4+and+0+give+the+same+code+in+the+first+line+%28bmg%2C+dg2%2C+ptl%29.+The+second+line+gives+the+same+code+as+%60b%5Bi%5D+-+a%5Bi%5D%60+%28dg2%29.%0A%0AOpenVINO%27s+%60mmad16x16%28%29%60+%28%60mmad.cl%60%29+is+hit%3A+on+bmg+all+240+byte+reads+take+lane+0.%0A%0AWrong+with+2.40.14+to+2.44.5+and+master+%60f690610%60.+The+64-bit+sub+only+where+64-bit+integers+are+emulated.%0A%0ACause%3A+%60GetRegionModifier%28%29%60+folds+the+lane+into+region+and+%60elementOffset%60%2C+even+if+the+caller+passed+%60regioning+%3D+false%60.+%60EmitUnpack4i8%28%29%60%2C+%60EmitPack4i8%28%29%60+and+%60EmitSubPair%28%29%60+ignore+both.+%60EmitAddPair%28%29%60+doesn%27t%2C+and+is+right.%0A%0AHonouring+%60regioning+%3D+false%60+should+fix+all+three+%28not+built%29.%0A%0ANot+run+on+hardware%2C+only+in+a+software+model+of+the+EU.+Found+with+the+help+of+an+AI+coding+assistant+%28Claude+Code%29.+%5BMore+kernels%2C+versions%2C+raw+results%5D%28https%3A%2F%2Fgithub.com%2Flearnrahulrai-ui%2Fgpus%2Fblob%2Fclaude%2Fawesome-hawking-mf13cx%2Fi915-formal-verification%2Fintel-official-compiler%2FLOST-LANE-REPORT-FOR-INTEL.md%29%0A) | [text](../intel-official-compiler/to-send/50.md) |
| 16 | half of a number is lost, hashcat misses passwords | [open filled-in issue](https://github.com/intel/intel-graphics-compiler/issues/new?title=Byte+swap+inside+an+if+destroys+data%2C+hashcat+misses+passwords%3A+emitLLVMbswap%28%29+swaps+in+place&body=%60%60%60c%0Auint+x+%3D+a%5Bi%5D%3B%0Aif+%28b%5Bi%5D+%26+1%29+%7B%0A+++x+%3D+%28x+%3C%3C+24%29+%7C+%28%28x+%3C%3C+8%29+%26+0xff0000u%29+%7C+%28%28x+%3E%3E+8%29+%26+0xff00u%29+%7C+%28x+%3E%3E+24%29%3B%0A+++s%5Bi%5D+%3D+b%5Bi%5D%3B%0A%7D%0Ar%5Bi%5D+%3D+x%3B%0A%60%60%60%0A%0A0xAABBCCDD+becomes+0xDDCC%2A%2ACCDD%2A%2A+instead+of+0xDDCC%2A%2ABBAA%2A%2A.+bmg%2C+IGC+2.44.5%3A%0A%0A%60%60%60%0Amov+%2832%7CM0%29++r11.3%3C4%3E%3Aub++r11.0%3C4%3B1%2C0%3E%3Aub%0Amov+%2832%7CM0%29++r11.0%3C4%3E%3Aub++r11.3%3C4%3B1%2C0%3E%3Aub++++++%3C-+old+byte+3+is+gone%0A%60%60%60%0A%0Ahashcat+6.2.6+with+rule+%60r%60+finds+17+of+32+passwords+because+of+this%2C+and+all+32+with+the+fix+below+%28dg2%29.%0A%0AWrong+on+dg2%2C+bmg+and+ptl%2C+with+every+version+tested+from+1.0.15468+%28Ubuntu+24.04%29+to+master+%60f690610%60.%0A%0ACause%3A+%60x%60+and+the+result+may+share+a+register%2C+since+an+instruction+reads+its+sources+before+it+writes.+%60emitLLVMbswap%28%29%60+turns+one+%60bswap%60+into+four+moves.+Copying+the+source+first+fixes+it%3A+%5Bpatch%5D%28https%3A%2F%2Fgithub.com%2Flearnrahulrai-ui%2Fgpus%2Fblob%2Fclaude%2Fawesome-hawking-mf13cx%2Fi915-formal-verification%2Fintel-official-compiler%2Fdraft-fix%2FDRAFT-byte-swap.patch%29.%0A%0ANot+run+on+hardware%2C+only+in+a+software+model+of+the+EU.+Found+with+the+help+of+an+AI+coding+assistant+%28Claude+Code%29.+%5BMore+kernels%2C+versions%2C+raw+results%5D%28https%3A%2F%2Fgithub.com%2Flearnrahulrai-ui%2Fgpus%2Fblob%2Fclaude%2Fawesome-hawking-mf13cx%2Fi915-formal-verification%2Fintel-official-compiler%2FBYTE-SWAP-REPORT-FOR-INTEL.md%29%0A) | [text](../intel-official-compiler/to-send/16.md) |
| 43 | minus 100 becomes 100 | [open filled-in issue](https://github.com/intel/intel-graphics-compiler/issues/new?title=Both+minus+signs+are+lost+in+v+%3D+-q%3B+s+%3D+1+-+q%3A+propagateType%28%29+drops+source+modifiers&body=%60%60%60c%0Aint+v+%3D+a%5Bi%5D%3B%0Aif+%28c%5Bi%5D+%26+1%29+%7B%0A+++short+q+%3D+%28short%29v%3B%0A+++v+%3D+-q%3B%0A+++s%5Bi%5D+%3D+1+-+q%3B%0A%7D%0Ar%5Bi%5D+%3D+v%3B%0A%60%60%60%0A%0AFor+v+%3D+100%2C+r+is+100+instead+of+-100%2C+and+s+is+101+instead+of+-99.+The+minus+is+in+the+vISA+text%2C+but+not+in+the+machine+code.%0A%0AWrong+on+dg2%2C+bmg+and+ptl%2C+with+2.40.14+to+2.44.5+and+master+%60f690610%60.%0A%0ACause%3A+%60propagateType%28%29%60+in+%60visa%2FOptimizer.cpp%60+rebuilds+each+use+without+its+modifier%3A%0A%0A%60%60%60cpp%0Aauto+NewOpnd+%3D+Builder.createSrcRegRegion%28NewDcl%2C+Opnd-%3EgetRegion%28%29%29%3B%0A%60%60%60%0A%0AReturning+false+if+a+use+has+a+modifier+fixes+it%3A+%5Bpatch%5D%28https%3A%2F%2Fgithub.com%2Flearnrahulrai-ui%2Fgpus%2Fblob%2Fclaude%2Fawesome-hawking-mf13cx%2Fi915-formal-verification%2Fintel-official-compiler%2Fdraft-fix%2FDRAFT-lost-minus.patch%29.%0A%0ANot+run+on+hardware%2C+only+in+a+software+model+of+the+EU.+Found+with+the+help+of+an+AI+coding+assistant+%28Claude+Code%29.+%5BMore+kernels%2C+versions%2C+raw+results%5D%28https%3A%2F%2Fgithub.com%2Flearnrahulrai-ui%2Fgpus%2Fblob%2Fclaude%2Fawesome-hawking-mf13cx%2Fi915-formal-verification%2Fintel-official-compiler%2FLOST-MINUS-REPORT-FOR-INTEL.md%29%0A) | [text](../intel-official-compiler/to-send/43.md) |
| 45, 46 | red and blue get mixed up | [open filled-in issue](https://github.com/intel/intel-graphics-compiler/issues/new?title=Red%2Fblue+swap+inside+an+if+loses+a+colour%3A+Repack4i8%2C+Pack4i8+and+PackI64+write+in+place&body=%60%60%60c%0Aif+%28flag%5Bi%5D+%26+1%29+px+%3D+as_uint%28as_uchar4%28px%29.zyxw%29%2C+count%5Bi%5D+%3D+1%3B+++%2F%2F+0xFF112233+becomes+0xFF112211%0Afor+%28uint+k+%3D+0%3B+k+%3C+n%5Bi%5D%3B+k%2B%2B%29+x+%3D+%28x+%3C%3C+32%29+%7C+b%5Bi+%2B+k%5D%3B++++++++++%2F%2F+both+halves+become+b%0A%60%60%60%0A%0Abmg%2C+IGC+2.44.5%3A%0A%0A%60%60%60%0Amov+%2832%7CM0%29++r11.0%3C4%3E%3Aub++r11.2%3C4%3B1%2C0%3E%3Aub%0Amov+%2832%7CM0%29++r11.2%3C4%3E%3Aub++r11.0%3C4%3B1%2C0%3E%3Aub++++++%3C-+byte+0+was+just+overwritten%0A%60%60%60%0A%0AFirst+line%3A+wrong+with+2.40.14%2C+2.43.10+and+2.44.5+on+dg2%2C+bmg+and+ptl.+Second+line%3A+wrong+with+2.44.5+and+master+%60f690610%60+on+bmg+and+ptl.%0A%0ACause%3A+source+and+result+may+share+a+register.+%60EmitRepack4i8%28%29%60%2C+%60EmitPack4i8%28%29%60%2C+%60EmitPackI64%28%29%60%2C+%60EmitPackI64Not%28%29%60%2C+%60EmitPackBfnI64%28%29%60+and+%60EmitPackPair%28%29%60+write+the+result+piece+by+piece%2C+while+later+pieces+still+read+the+source.+Reading+from+a+copy+fixes+it%3A+%5Bpatch%5D%28https%3A%2F%2Fgithub.com%2Flearnrahulrai-ui%2Fgpus%2Fblob%2Fclaude%2Fawesome-hawking-mf13cx%2Fi915-formal-verification%2Fintel-official-compiler%2Fdraft-fix%2FDRAFT-pieces-in-place.patch%29.%0A%0ANot+run+on+hardware%2C+only+in+a+software+model+of+the+EU.+Found+with+the+help+of+an+AI+coding+assistant+%28Claude+Code%29.+%5BMore+kernels%2C+versions%2C+raw+results%5D%28https%3A%2F%2Fgithub.com%2Flearnrahulrai-ui%2Fgpus%2Fblob%2Fclaude%2Fawesome-hawking-mf13cx%2Fi915-formal-verification%2Fintel-official-compiler%2FPIECES-IN-PLACE-REPORT-FOR-INTEL.md%29%0A) | [text](../intel-official-compiler/to-send/45.md) |
| 47 | sign of a small product is taken too early | [open filled-in issue](https://github.com/intel/intel-graphics-compiler/issues/new?title=char+y+%3D+x+%2A+3%3B+y+%2F+4+is+wrong%3A+the+sign+is+taken+from+the+16-bit+product&body=%60%60%60c%0Achar+y+%3D+x+%2A+3%3B%0Ar%5Bi%5D+%3D+y+%2F+4%3B%0A%60%60%60%0A%0AFor+x+%3D+50%2C+y+is+-106+and+y+%2F+4+is+-26.+IGC+2.44.5+returns+-27+on+dg2%2C+since+it+tests+the+sign+of+150%3A%0A%0A%60%60%60%0Amul+%2816%7CM0%29++%28lt%29f0.0++r25.0%3C1%3E%3Aw++r18.0%3C4%3B1%2C0%3E%3Ab++3%3Aw%0Amov+%2816%7CM0%29++++++++++++r3.0%3C1%3E%3Ab+++r25.0%3C2%3B1%2C0%3E%3Ab%0A%60%60%60%0A%0AWrong+with+2.40.14+to+2.44.5+and+master+%60f690610%60%2C+on+platforms+with+32-byte+GRFs.%0A%0ACause%3A+the+compare+is+folded+into+the+%60mul%60+while+its+destination+is+a+byte.+%60HWConformity%3A%3AfixDstAlignment%28%29%60+then+turns+the+destination+into+a+word+and+keeps+the+modifier.+Not+folding+it+into+a+%60mul%60+with+a+byte+destination+fixes+it%3A+%5Bpatch%5D%28https%3A%2F%2Fgithub.com%2Flearnrahulrai-ui%2Fgpus%2Fblob%2Fclaude%2Fawesome-hawking-mf13cx%2Fi915-formal-verification%2Fintel-official-compiler%2Fdraft-fix%2FDRAFT-byte-product-sign.patch%29.%0A%0ANot+run+on+hardware%2C+only+in+a+software+model+of+the+EU.+Found+with+the+help+of+an+AI+coding+assistant+%28Claude+Code%29.+%5BMore+kernels%2C+versions%2C+raw+results%5D%28https%3A%2F%2Fgithub.com%2Flearnrahulrai-ui%2Fgpus%2Fblob%2Fclaude%2Fawesome-hawking-mf13cx%2Fi915-formal-verification%2Fintel-official-compiler%2FBYTE-PRODUCT-SIGN-REPORT-FOR-INTEL.md%29%0A) | [text](../intel-official-compiler/to-send/47.md) |
| 18 | add_sat(7, 7) gives 9223372036854775807 | [open filled-in issue](https://github.com/intel/intel-graphics-compiler/issues/new?title=add_sat%287%2C+7%29+on+long+returns+LONG_MAX%3A+select+-%3E+and+in+CustomSafeOptPass+is+not+safe+for+poison&body=%60add_sat%28a%2C+a%29%60+on+%60long%60+saturates+for+every+value+except+0.+%60int%60+and+%60short%60+are+right.%0A%0AWrong+on+dg2%2C+bmg+and+ptl%2C+with+2.43.10+and+2.44.5%2C+which+are+built+with+LLVM+22.+Right+with+LLVM+16+and+17.%0A%0ACause%3A+%60CustomSafeOptPass%3A%3AvisitSelectInst%28%29%60+turns+%60select+i1+%25x%2C+i1+%25y%2C+i1+false%60+into+%60and+i1+%25x%2C+%25y%60.+The+%60select%60+hides+a+poison+%60%25y%60%2C+the+%60and%60+doesn%27t.+In+%60add_sat%28%29%60+this+is+%60x+%3E+0+%26%26+y+%3E+LONG_MAX+-+x%60%2C+where+the+subtraction+has+%60nsw%60.+LLVM+22+then+drops+both+guards.%0A%0AFreezing+%60%25y%60+should+fix+it+%28not+built%29.%0A%0ANot+run+on+hardware%2C+only+in+a+software+model+of+the+EU.+Found+with+the+help+of+an+AI+coding+assistant+%28Claude+Code%29.+%5BMore+kernels%2C+versions%2C+raw+results%5D%28https%3A%2F%2Fgithub.com%2Flearnrahulrai-ui%2Fgpus%2Fblob%2Fclaude%2Fawesome-hawking-mf13cx%2Fi915-formal-verification%2Fintel-official-compiler%2FADD-SAT-REPORT-FOR-INTEL.md%29%0A) | [text](../intel-official-compiler/to-send/18.md) |
| 48 | an instruction gets an input which it does not support | [open filled-in issue](https://github.com/intel/intel-graphics-compiler/issues/new?title=dp4a+gets+a+%3Auw+source%3A+a+widening+mov+is+propagated+into+its+packed+4x8+operand&body=%60%60%60c%0Ar%5Bi%5D+%3D+dot_4x8packed_ss_int%28a%5Bi%5D%2C+b%5Bi%5D%29%3B+++%2F%2F+global+const+uint+%2Aa%2C+global+const+ushort+%2Ab%0A%60%60%60%0A%0Adg2%2C+IGC+2.44.5%3A%0A%0A%60%60%60%0Aload.ugm.d16u32.a32+%2816%7CM0%29++r24%3A2++...%0Adp4a+%2816%7CM0%29++r26.0%3C1%3E%3Ad++0%3Aw++r21.0%3C1%3B0%3E%3Ad++r24.0%3C2%3E%3Auw%0A%60%60%60%0A%0A%60DP4A.md%60+allows+only+D+and+UD+here.+I+don%27t+know+what+the+hardware+does+with+it.%0A%0ASeen+with+2.40.14+to+2.44.5+and+master+%60f690610%60.+On+Xe2+and+Xe3+only+if+the+16-bit+value+is+in+a+register+already.%0A%0ACause%3A+%60G4_INST%3A%3AcanPropagateTo%28%29%60+propagates+the+widening+%60mov%60.+That+is+right+for+a+number%2C+but+not+for+four+packed+bytes.+Not+doing+it+for+src1+and+src2+of+%60dp4a%60+fixes+it%3A+%5Bpatch%5D%28https%3A%2F%2Fgithub.com%2Flearnrahulrai-ui%2Fgpus%2Fblob%2Fclaude%2Fawesome-hawking-mf13cx%2Fi915-formal-verification%2Fintel-official-compiler%2Fdraft-fix%2FDRAFT-dot-product-input.patch%29.%0A%0ANot+run+on+hardware%2C+only+in+a+software+model+of+the+EU.+Found+with+the+help+of+an+AI+coding+assistant+%28Claude+Code%29.+%5BMore+kernels%2C+versions%2C+raw+results%5D%28https%3A%2F%2Fgithub.com%2Flearnrahulrai-ui%2Fgpus%2Fblob%2Fclaude%2Fawesome-hawking-mf13cx%2Fi915-formal-verification%2Fintel-official-compiler%2FDOT-PRODUCT-REPORT-FOR-INTEL.md%29%0A) | [text](../intel-official-compiler/to-send/48.md) |
| 17 | lanes 16 to 31 take a value of a wrong lane | [open filled-in issue](https://github.com/intel/intel-graphics-compiler/issues/new?title=64-bit+xor+with+sub_group_broadcast+in+SIMD32%3A+lanes+16+to+31+use+the+value+of+lane+16&body=%60%60%60c%0Ar%5Bi%5D+%3D+a%5Bi%5D+%5E+sub_group_broadcast%28a%5Bi%5D%2C+0u%29%3B+++%2F%2F+ulong%2C+SIMD32%0A%60%60%60%0A%0Abmg%2C+IGC+2.44.5%3A%0A%0A%60%60%60%0Axor+%2816%7CM0%29+++r7.0%3C1%3E%3Ad+++r17.1%3C2%3B1%2C0%3E%3Ad++r21.0%3C0%3B1%2C0%3E%3Ad++++++%3C-+lane+0%0Axor+%2816%7CM16%29++r8.0%3C1%3E%3Ad+++r19.1%3C2%3B1%2C0%3E%3Ad++r22.0%3C0%3B1%2C0%3E%3Ad++++++%3C-+lane+16%2C+should+be+r21.0%0A%60%60%60%0A%0A%60and%60+and+%60or%60+are+wrong%2C+too.+bmg+and+ptl%2C+2.40.14+to+2.44.5.%0A%0ACause%3A+%60EmitBitwiseI64Halves%28%29%60%2C+%60EmitPackI64%28%29%60%2C+%60EmitPackI64Not%28%29%60%2C+%60EmitPackPair%28%29%60+and+%60EmitPackBfnI64%28%29%60+move+the+source+on+by+16+lanes+for+the+second+half%2C+unless+it+is+uniform.+A+folded+broadcast+is+not+uniform%2C+but+has+the+region+%60%3C0%3B1%2C0%3E%60.+Not+moving+it+should+fix+this%3A+%5Bpatch%5D%28https%3A%2F%2Fgithub.com%2Flearnrahulrai-ui%2Fgpus%2Fblob%2Fclaude%2Fawesome-hawking-mf13cx%2Fi915-formal-verification%2Fintel-official-compiler%2Fdraft-fix%2FDRAFT-broadcast.patch%29+%28compiled%2C+not+tested%29.%0A%0ANot+run+on+hardware%2C+only+in+a+software+model+of+the+EU.+Found+with+the+help+of+an+AI+coding+assistant+%28Claude+Code%29.+%5BMore+kernels%2C+versions%2C+raw+results%5D%28https%3A%2F%2Fgithub.com%2Flearnrahulrai-ui%2Fgpus%2Fblob%2Fclaude%2Fawesome-hawking-mf13cx%2Fi915-formal-verification%2Fintel-official-compiler%2FBROADCAST-REPORT-FOR-INTEL.md%29%0A) | [text](../intel-official-compiler/to-send/17.md) |

## When somebody answers

- Show a question of a person to your agent on same day, and answer it yourself, short, below each quoted sentence.
- Machines (Patchwork, CI, LGCI) need no answer. A machine called sashiko on list netdev does need one.
- "Applied" means accepted.
