# Rerun of every TLA+ model on branch claude/awesome-hawking-mf13cx (2026-12-27)
TLC from tlaplus GitHub release tag v1.8.0 (reports 2026.12.27 rev 52a6ba2), Java 21, 4 cores. Raw log: logs/existing-runsh.txt.
Result: every model gives result that its folder claims. 0 mismatch.
- power-well: PowerWell holds; PowerDomains holds; BUGGY breaks SafeAccess; refinement fails (as README says).
- xe-g2h-credits: 3 bug setups break CreditConservation / SenderProgress; 2 fixed setups hold.
- xe-rediscovered: 4 historic setups break; 3 fixed hold.
- dmem-protection: 13/13 as expected.
- xe-page-reclaim: 9/9 as expected.
- xe-pte-notes: 11/11 as expected.
- xe-svm-stale-map: 10/10 as expected.
Models no run.sh covered (run now for first time by script):
- xe-userptr-tlb: Bug breaks ReturnedMeansUnreachable (83 states); Fixed, Fixed3, FixedV2, FixedV2x3 hold.
- xe-multi-queue v1: DriverLive breaks FastFaultsNeedNoHelp; DriverState and TemptingFix break NoFaultWaitsWhileAWorkerSleeps; DriverSane, Fixed2, Fixed3, LoneWorker, PokeAll2, PokeAll3 hold.
- xe-multi-queue v2: Cache1, Cache2, Cache2b, Cache3, Cache3b hold (patch v2 holds up to 3 workers).
Not modelled at all on branch: xe-tlb-timeout (timeout recovery = banned kind, left), rattle-credits (Rattle, not TLA).
