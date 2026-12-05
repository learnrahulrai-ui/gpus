# P08 — WinDbg TDR dump triage

Platform: Windows only. This exercise cannot run in the recorded Ubuntu environment.

The fixture below is synthetic teaching data. It is not a real minidump, a real driver trace, or a claim about a particular NVIDIA driver.

## Synthetic fixture

```text
BUGCHECK_CODE: 116
BUGCHECK_NAME: VIDEO_TDR_FAILURE
IMAGE_NAME: nvlddmkm.sys
MODULE_NAME: nvlddmkm
FAILURE_BUCKET_ID: 0x116_IMAGE_nvlddmkm.sys
OS: Windows 10 x64
GPU vendor: NVIDIA
DUMP TYPE: kernel minidump
```

## Tasks

1. Separate the facts supplied by the dump summary from conclusions that require more evidence.
2. State exactly what bugcheck 0x116 establishes.
3. State what `IMAGE_NAME` and `MODULE_NAME` identify. Do not treat a blamed module as proof of root cause.
4. On a real dump, run `!analyze -v`, `.bugcheck`, `kv`, `lmvm nvlddmkm` and `lmvm dxgkrnl`.
5. Record the exact driver image timestamp, file version, symbol status and stack frames from the real dump.
6. Compare the dump with Windows System event logs around the same time. Record display-driver reset events and device reconnects.
7. List the missing evidence needed before assigning the failure to the vendor driver, hardware, power, PCIe or another component.

## Evidence rule

A synthetic fixture is a reasoning exercise only. For a real diagnosis, use the original dump, matching Microsoft symbols, exact driver binary version, OS build, event logs and a reproducible trigger. Do not publish serial numbers, usernames, file paths containing personal data or memory dumps without checking them for private data.

## Primary references

- [Microsoft: Timeout Detection and Recovery (TDR)](https://learn.microsoft.com/en-us/windows-hardware/drivers/display/timeout-detection-and-recovery)
- [Microsoft: Bug Check 0x116 VIDEO_TDR_FAILURE](https://learn.microsoft.com/en-us/windows-hardware/drivers/debugger/bug-check-0x116---video-tdr-failure)

This worksheet does not contain a real crash dump or a root-cause answer.
