#!/bin/bash
# For a human, in a real terminal. Agents must not run this.
# Works in a terminal inside your browser (GitHub Codespaces) and on any Linux computer.
#
#   bash start.sh        needed 1 time. After that: send.sh
#
# It gets b4 (a mail tool of Linux developers), asks your name and mail address,
# makes a key and registers it at kernel.org. No mail password is needed.
set -u
die() { printf '\nSTOP: %s\nNothing was sent to Linux.\n' "$*"; exit 1; }
[ -t 0 ] && [ -t 1 ] || die "this needs a human in a terminal."
unset GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL
here=$(cd "$(dirname "$0")" && pwd); venv=$HOME/gifts/b4; PATH=$PATH:$venv/bin
for t in git perl python3; do command -v $t >/dev/null || die "$t is missing here."; done

if ! command -v b4 >/dev/null; then
  echo "1. Getting b4. About 1 minute."
  python3 -m venv "$venv" && "$venv/bin/pip" install -q --disable-pip-version-check b4 || die "could not get b4. Paste text above to Claude."
else
  echo "1. b4 is here already."
fi

echo; echo "2. Who are you? Everybody on Linux lists will see this."
trim() { local t=$1; t=${t#"${t%%[![:space:]]*}"}; printf %s "${t%"${t##*[![:space:]]}"}"; }
name=$(trim "$(git config user.name)"); mail=$(trim "$(git config user.email)")
case $mail in *noreply.github.com) mail=;; esac
read -r -p "Your real name [$name]: " a; name=$(trim "${a:-$name}")
read -r -p "Your mail address [$mail]: " a; mail=$(trim "${a:-$mail}")
[ -n "$name" ] || die "Linux wants a name."
[[ $mail =~ ^[^[:space:]\<\>@]+@[^[:space:]\<\>@]+\.[^[:space:]\<\>@]+$ ]] || die "this is not a mail address: $mail"
git config --global user.name "$name"; git config --global user.email "$mail"

git config --global b4.send-endpoint-web "${GIFTS_ENDPOINT:-https://lkml.kernel.org/_b4_submit}"
if [ -z "$(git config --global patatt.signingkey)" ]; then
  key=$(date +%Y%m%d%H%M)
  patatt genkey -n "$key" > /dev/null 2>&1 || die "could not make a key."
  git config --global patatt.signingkey "ed25519:$key"; git config --global patatt.selector "$key"
fi

if [ "$(git config --global gifts.registered)" = "$mail" ]; then
  echo; echo "3. kernel.org knows you already."
else
  echo; read -r -p "3. Press Enter, then kernel.org mails a code to $mail. "
  t=$(echo | b4 send --web-auth-new 2>&1); echo "$t" | grep -q 'Challenge generated' || { echo "$t" | tail -5; die "kernel.org did not send a code. Paste text above to Claude."; }
  echo "Sent. Look in your mail, in Spam too. It can take some minutes."
  read -r -p "Paste its code here (long, with dashes): " code; code=${code%"${code##*[![:space:]]}"}; code=${code##* }
  [ -n "$code" ] || die "no code. Start again: bash $here/start.sh"
  t=$(b4 send --web-auth-verify "$code" 2>&1); echo "$t" | grep -qi 'verified' || { echo "$t" | tail -5; die "kernel.org did not accept that code. Paste text above to Claude."; }
  git config --global gifts.registered "$mail"
fi

echo; echo "Ready. Now try it on yourself, nobody else gets a mail:"
echo; echo "    bash $here/send.sh 53 --me"; echo
