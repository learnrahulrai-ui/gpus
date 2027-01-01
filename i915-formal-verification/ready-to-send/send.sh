#!/bin/bash
# For a human, in a real terminal. Agents must not run this: only a human may sign and send Linux patches.
#
#   bash send.sh 53 --dry     goes through everything and sends nothing. Start with this.
#   bash send.sh 53 --me      same, and mails it only to yourself after you type ME
#   bash send.sh 53           same, and mails it to Linux after you type SEND
#
# New machine, or a terminal inside your browser? Run start.sh before.
# Numbers: hmm GPU writes vanish (bug 61) | udmabuf its twin | fork GPU and copied programs (bug 62) | 53 vsock | 2 userptr | 1 page fault | 55 shared GPU | 3 TLB timeout | 9 page tables (9 to 14)
#          5 GPU cache | 4 reply credits | 56 read-only memory | 7 video memory (7 and 8, when patch for bug 6 is applied)
#          1v3 bug 1 without its second wakeup, 2v3 bug 2 with a shorter text: only if a reviewer asks for that
# Needs git, perl and b4 (https://b4.docs.kernel.org). Downloads about 300 MB per source tree, only once.
set -u
top=$(cd "$(dirname "$0")/.." && pwd); W=${GIFTS:-$HOME/gifts}/trees
die() { printf '\nSTOP: %s\nNothing was sent.\n' "$*"; exit 1; }
stopped() { printf '\nSTOP: b4 stopped. Do not try again before somebody has read its text above. Paste it to Claude.\n'; exit 1; }
# asks again after a typing mistake; "stop" ends it
ask() { local a; while :; do printf '\n%s ' "$1"; read -r a || return 1; a=${a%"${a##*[![:space:]]}"}; [ "$a" = "$2" ] && return 0; [ "$a" = stop ] && return 1; echo "Not right. Type: $2     (or: stop)"; done; }
[ -t 0 ] && [ -t 1 ] || die "this needs a human in a terminal."
bug=${1:-}; dry=${2:-}; rev=1; pre=; below=; list=intel-xe@lists.freedesktop.org; tree=xe
url=https://gitlab.freedesktop.org/drm/xe/kernel.git; branch=drm-xe-next
case $bug/$dry in
1/|2/) die "version 2 of this patch was sent on 31 December. Do not send it again.";;
53/|61/) die "this patch was sent on 1 January. Do not send it again.";;
6/*) die "bug 6 was sent alone on 1 January. For bugs 7 and 8: send.sh 7";;
esac
case $bug in
53) tree=net url=https://git.kernel.org/pub/scm/linux/kernel/git/netdev/net.git branch=main pre=net list=netdev@vger.kernel.org
    d=vsock-virtual-machines p='0001-vsock-virtio-*.patch' c=ready-to-send/covers/bug-53.txt;;
hmm) tree=net url=https://git.kernel.org/pub/scm/linux/kernel/git/netdev/net.git branch=main list=linux-mm@kvack.org   # this tree has newest mm/hmm.c, and you have it already
    d=linux-loses-gpu-writes p='000*.patch' c=linux-loses-gpu-writes/cover.txt;;
udmabuf) d=linux-loses-gpu-writes/udmabuf p='0001-*.patch' c=linux-loses-gpu-writes/udmabuf/cover.txt list=dri-devel@lists.freedesktop.org;;
fork) d=linux-fork-and-gpu p='000*.patch' c=linux-fork-and-gpu/cover.txt list=dri-devel@lists.freedesktop.org;;
55) d=xe-mert-flush p='0001-*.patch' c=ready-to-send/covers/bug-55.txt;;
56) d=xe-svm-read-only p='000*.patch' c=xe-svm-read-only/cover.txt pre=RFC;;
2)  d=xe-userptr-tlb p='v2-0001-*.patch' c=xe-userptr-tlb/cover-v2.txt rev=2;;
1)  d=xe-multi-queue/version-2 p='v2-0001-*.patch' c=xe-multi-queue/version-2/cover-v2.txt rev=2;;
1v3) d=xe-multi-queue/version-3-if-asked p='v3-0001-*.patch' c=xe-multi-queue/version-3-if-asked/cover.txt rev=3;;
2v3) d=xe-userptr-tlb/version-3-if-asked p='v3-0001-*.patch' c=xe-userptr-tlb/version-3-if-asked/cover.txt rev=3;;
3)  d=xe-tlb-timeout p='v2-0001-*.patch' c=xe-tlb-timeout/cover.txt rev=2;;
9)  d=xe-pte-notes p='000*.patch' c=xe-pte-notes/cover.txt;;
5)  d=xe-page-reclaim p='0001-*.patch' c=ready-to-send/covers/bug-5.txt;;
4)  d=xe-g2h-credits p='0001-*.patch' c=ready-to-send/covers/bug-4.txt pre=RESEND;;
61) d=dmem-protection/patch-1-alone p='0001-*.patch' c=dmem-protection/patch-1-alone/cover.txt list=dri-devel@lists.freedesktop.org;;
7)  d=dmem-protection/after-patch-1 p='000*.patch' c=dmem-protection/after-patch-1/cover.txt list=dri-devel@lists.freedesktop.org
    # these 2 need patch 1, which was sent alone. Put it below them while newest source does not have it
    below=dmem-protection/patch-1-alone/0001-cgroup-dmem-Respect-protection-if-only-the-root-cgro.patch belowif='if (!parent_dmemcs(limit_pool->cs))' belowfile=kernel/cgroup/dmem.c;;
*)  sed -n '2,13s/^# \{0,1\}//p' "$0"; exit 1;;
esac
# GitHub's browser terminal may set these to its own name, and that name would end up in your signature
unset GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL
case $dry in ''|--dry|--me) ;; *) die "unknown word: $dry";; esac
PATH=$PATH:$HOME/gifts/b4/bin
for t in git perl b4; do command -v $t >/dev/null || die "$t is missing here. Run: bash $top/ready-to-send/start.sh"; done
name=$(git config user.name); mail=$(git config user.email)
[ -n "$name" ] && [ -n "$mail" ] || die "git does not know your name. Run: bash $top/ready-to-send/start.sh"
# as git writes them, without spaces around
ident=$(git var GIT_AUTHOR_IDENT) || die "git does not accept your name. Run: bash $top/ready-to-send/start.sh"
name=${ident%% <*}; mail=${ident#*<}; mail=${mail%%>*}
case $mail in *noreply.github.com) die "Linux needs a real mail address. Run: bash $top/ready-to-send/start.sh";; esac
files=$(ls "$top/$d"/$p) || die "patch file not found in $d."; n=$(echo "$files" | wc -l)

echo "1. Getting newest source ($tree). First time: several minutes."
mkdir -p "$W" && { [ -d "$W/$tree/.git" ] || git clone -q --depth 1 --single-branch --branch $branch $url "$W/$tree"; } && cd "$W/$tree" || die "download failed. Try again."
git config commit.gpgsign false
git fetch -q --depth 1 origin $branch || die "download failed. Try again."
base=$(git rev-parse FETCH_HEAD); [ -z "$(git status --porcelain)" ] || die "somebody changed files in $W/$tree."
git switch -q -c "gift-$bug-$(date +%m%d-%H%M%S)" "$base" || die "could not make a branch."

if [ -n "$below" ] && grep -qF "$belowif" "$belowfile"; then
  echo "   Patch for bug 6 is not applied in newest source yet."
  [ -n "$dry" ] || ask "Send these patches only if somebody has asked for them. If so, type ASKED:" ASKED || die "wait until patch for bug 6 is applied."
  sed "s/^From: REPLACE ME <.*>\$/From: $name <$mail>/" "$top/$below" | git am -q || { git am --abort; die "the patch below this series does not fit any more."; }
  base=$(git rev-parse HEAD)
fi
echo "2. Applying patch, $n in total."
echo "$files" | while read -r f; do sed "s/^From: REPLACE ME <.*>\$/From: $(printf %s "$name" | sed 's/[&/\]/\\&/g') <$(printf %s "$mail" | sed 's/[&/\]/\\&/g')>/" "$f"; done > .git/gift.mbox
git am -q .git/gift.mbox || { git am --abort; die "patch does not fit any more: somebody changed this code, maybe repaired it. Do not send it. Look at the newest mails about it."; }

echo "3. Read it now. Arrow keys move, q ends."; sleep 1
git log -p --reverse "$base..HEAD" > .git/gift.txt; pager=${PAGER:-less}; command -v ${pager%% *} >/dev/null || pager=more; $pager .git/gift.txt
ask "Can you explain this change without help? Type yes:" yes || die "read $d/ on GitHub before you send it."
echo; echo "Linux wants your signature. It means: I may give this code away, and I stand behind it. Full text: https://developercertificate.org"
echo "Wrong name below? Type stop, then run: bash $top/ready-to-send/start.sh"
ask "Type your name to sign. git knows you as: $name" "$name" || die "not signed."
git rebase -q --signoff "$base" >/dev/null 2>&1 || die "signing failed."
[ "$(git log --format=%B "$base..HEAD" | grep -cxF "Signed-off-by: $name <$mail>")" = "$n" ] || die "your signature is not in every patch."

echo; echo "4. Checking."
# our download has no history, so the checker cannot look up old commit ids
./scripts/checkpatch.pl --strict --ignore UNKNOWN_COMMIT_ID -g "$base..HEAD" > .git/gift.check 2>&1; grep -E '^(ERROR|WARNING):' .git/gift.check && die "checker complains, see $W/$tree/.git/gift.check"
grep -E '^total:' .git/gift.check
b4 prep -q -e "$base" >/dev/null 2>&1 || b4 prep -e "$base" >/dev/null || die "b4 could not start."
[ $rev = 1 ] || b4 prep --force-revision $rev >/dev/null 2>&1 || die "b4: version number."
[ -z "$pre" ] || b4 prep --set-prefixes $pre >/dev/null 2>&1 || die "b4: prefix."
sed 's/V1_MESSAGE_ID/20261223-userptr-tlb-wait-v1-1-57cd101144d6@gmail.com/' "$top/$c" > .git/gift.cover
GIT_EDITOR="cp $PWD/.git/gift.cover" b4 prep --edit-cover >/dev/null 2>&1 || die "b4: notes."
b4 prep --auto-to-cc > .git/gift.cc 2>&1 || die "b4 could not find addresses, see $W/$tree/.git/gift.cc"
b4 prep --check > .git/gift.b4check 2>&1
b4 send --use-web-endpoint --dry-run > .git/gift.mail 2>&1 || { tail -5 .git/gift.mail; die "b4 could not build the mail. If it speaks of a key: bash $top/ready-to-send/start.sh"; }
grep -q "$list" .git/gift.mail || die "$list is not among receivers."
grep -q 'REPLACE ME\|EDITME\|V1_MESSAGE_ID' .git/gift.mail && die "a placeholder is still in the mail."
echo; echo "5. This is what goes out:"; sed -n '/| *From:/,/^ *| *$/p' .git/gift.mail | grep -v 'X-Developer\|Message-Id\| i=\| b[h]*=\| h=\|[A-Za-z0-9+/=]\{50,\}' | head -40; grep 'Would have sent' .git/gift.mail
echo "   Whole mail: less $W/$tree/.git/gift.mail"
if [ "$dry" = --me ]; then
  ask "Type ME to mail it only to $mail:" ME || die "you stopped it."
  b4 send --use-web-endpoint --reflect || stopped
  printf '\nMailed only to you. Read it there. To mail it to Linux: bash send.sh %s\n' "$bug"; exit 0
fi
[ -z "$dry" ] || { printf '\nDry run is done. Nothing was sent. To send: bash send.sh %s\n' "$bug"; exit 0; }
ask "Type SEND to mail it to everybody above:" SEND || die "you stopped it."
b4 send --use-web-endpoint || stopped
echo "Sent. Note its link in DONE.txt, and look for answers each day."
